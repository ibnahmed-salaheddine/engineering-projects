# Off-grid solar house in Azilal

Sizing of a photovoltaic system for a rural house (1.46 kWh per day), with the battery, the MPPT converter, the cables, the protections and a cost study.

## Files

| File | What it does |
| --- | --- |
| `sizing.m` | Energy needs, panels, battery, inverter and boost converter, step by step |
| `battery_balance.m` | Battery charge over 4 days of December, two of them very cloudy |
| `cables_protection.m` | Cable sections (voltage drop and current capacity), fuses and breakers |
| `economics.m` | Cost over 20 years against a diesel generator, CO2 avoided |
| `mppt_po.m` | MPPT algorithm (Perturb & Observe) for the boost converter |
| `test_mppt.m` | Test of the algorithm without Simulink, with irradiance steps |
| `simulink/init_models.m` | Time steps of the two Simulink models |
| `simulink/pv_azilal.slx` | Panels, boost converter and battery, with a fixed duty cycle |
| `simulink/pv_azilal_mppt.slx` | Same circuit with the MPPT algorithm |

## Run it

MATLAB R2023a. Open this folder and run any script.

The two Simulink models also need Simscape Electrical. In the `simulink` folder, run `init_models` first: it sets the time steps used by both models. Then open a model and click Run.

## Main results

| Quantity | Value |
| --- | --- |
| Panels | 3 × 255 W in parallel (765 W) |
| Battery | 48 V, 100 Ah, for 2 days of autonomy |
| Inverter | 1000 W |
| Lowest battery charge over the 4 days | 48 % |
| Cost over 20 years | 50,500 MAD, against 175,896 MAD for diesel |
| Payback time | about 3 years |

## Limits

- This is a design study: the system was not built.
- The battery model uses constant efficiencies and starts at 60 % of charge.
- The prices are indicative (Morocco, December 2026), without discounting.
- `test_mppt.m` uses an ideal converter without losses, so its efficiency close to 100 % is not the efficiency of a real converter.

Solar data: PVGIS-SARAH3, average 2016-2023.
