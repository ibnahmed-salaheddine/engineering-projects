# Fault detection on a 3-zone distribution grid

A simulated distribution grid sends its measurements to a simulated Siemens S7-1500 PLC. The PLC detects the fault, raises the alarms and orders the load shedding. A second part compares this logic with machine learning models.

```
Simulink grid model  ->  MATLAB (scada_live.m)  ->  S7-1500 in PLCSIM Advanced  ->  WinCC screens
                     ->  dataset.mat            ->  Python (thresholds, SVM, trees, LSTM)
```

Three faults are simulated:

1. phase loss in zone 1,
2. loss of the substation of zone 2,
3. under-frequency after the loss of 25 % of the production.

## Files

**`plc/`**

- `FB_Surveillance.scl`: data block, monitoring function block and main program, to import in TIA Portal as an external source.

**`matlab/`**

- `grid_3zones.slx`: Simulink model of the grid (one source, three transformers, three zones).
- `prepare_load.m`: loads the consumption of the three zones on the peak day.
- `frequency_scenario.m`: frequency after the loss of a power plant, with and without load shedding.
- `scada_live.m`: sends the measurements to the PLC in real time and reads its decision.
- `check_model.m`: quick test of the Simulink model.
- `ml_build_dataset.m`: builds the training data. `ml_measurements.m`, `ml_set_breaker.m` and `ml_find_loads.m` are its helper functions.
- `simulations.mat`: results of the 120 Simulink runs, so the dataset can be rebuilt without running them again.

**`machine-learning/`**

- `compare_models.py`: trains and compares the six methods.
- `summary_5_seeds.py`: repeats the comparison five times and gives the mean and the standard deviation.
- `dataset.mat`: 1,600 windows of 15 seconds, 400 per class.
- `results/`: tables and charts.

## Run it

**Frequency scenario and model test** (MATLAB R2023a, Simulink, Simscape Electrical), in `matlab/`:

```matlab
frequency_scenario
check_model
```

**Machine learning**, in `machine-learning/`:

```
pip install numpy scipy matplotlib scikit-learn xgboost tensorflow
python compare_models.py
```

**With the PLC** (TIA Portal V20, PLCSIM Advanced, WinCC): import `FB_Surveillance.scl`, start an instance named `PFA`, run MATLAB as administrator, then for the under-frequency:

```matlab
frequency_scenario
scada_live(3)
```

For faults 1 and 2, run `prepare_load`, set the opening time of the breakers in the model, simulate it with `out = sim('grid_3zones');`, then call `scada_live(1)` or `scada_live(2)`.

## Results

Frequency after the loss of 25 % of the production:

| | Minimum | After 30 s |
| --- | --- | --- |
| Without load shedding | 48.71 Hz | 49.40 Hz |
| With 5 % load shedding | 48.87 Hz | 49.52 Hz |

**Detection of the under-frequency**, average F1 score over 5 runs (1 = perfect):

| Method | Normal noise | Noise × 3 | Noise × 5 |
| --- | --- | --- | --- |
| Thresholds | 0.51 | 0.53 | 0.53 |
| SVM | 1.00 | 0.79 | 0.03 |
| Random Forest | 1.00 | 0.84 | 0.36 |
| XGBoost | 0.99 | 0.68 | 0.67 |
| LSTM | 0.99 | 0.99 | 0.97 |
| CNN-LSTM | 1.00 | 0.97 | 0.93 |

The values on my website come from an earlier run. They differ by 0.02 at most.

![F1 score of each method as the sensor noise increases](machine-learning/results/noise_per_fault.png)

## How the test stays fair

All the windows that come from the same hour of the day go either to training or to test, never to both. Without this rule, the test set would contain near-copies of the training windows. The settings of the models are chosen on the training set only.

## Limits

- All the measurements are simulated, and only one fault happens at a time.
- The under-frequency comes from a simplified equation of the whole grid, not from the Simulink model.
- The PLC is simulated. The logical next step is an OPC UA link with a real PLC.
- The TIA Portal project and the WinCC screens are not included.

## PLC tag names

The tag names are in French, as in the TIA Portal project.

| Tag | Meaning |
| --- | --- |
| `Etat`, `EtatF` | State of the zones, state of the frequency |
| `Deseq1` | Voltage unbalance of zone 1 |
| `Delestage` | Load shedding |
| `Def_Code`, `Def_Zone` | Fault code, faulty zone |
| `Part_pct` | Share of the load that is cut |
| `Coupure_min`, `Reparation_h` | Outage time, repair time |
| `Cout_MAD` | Estimated cost |
| `Heure_h`, `Heure_min` | Simulated time |
| `Vie` | Life counter of the link |
| `Alarmes` | Alarm word |

## Data source

`load_peak_day.csv` is 24 July 2017, taken from *Power Consumption of Tetouan City*, A. Salam and A. El Hibaoui, 2018, UCI Machine Learning Repository, https://doi.org/10.24432/C5B034, licence [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changes: one day selected, values rounded to 1 kW, columns renamed.
