# Smart irrigation for a micro-farm

A small model chooses the pump flow rate from the temperature, the air humidity and the crop. It is then converted to C++ to run on an ESP32.

## Files

| File | What it does |
| --- | --- |
| `irrigation_model.ipynb` | Trains and compares three models, then writes the C++ code |
| `irrigation_model.h` | The decision tree in C++, ready to include in an ESP32 program |

## Use the model in an ESP32 program

```cpp
#include "irrigation_model.h"

// humidity in %, temperature in °C, 0 = potato, 1 = tomato, 2 = wheat
float flow = predict(55.0f, 28.0f, 1.0f);   // 0 to 100
```

## Train it again

```
pip install pandas scikit-learn matplotlib jupyter
```

The notebook needs `cropdata_updated.csv`, a public crop dataset with the columns `crop ID`, `soil_type`, `Seedling Stage`, `MOI`, `temp`, `humidity` and `result`. It is not included because I do not know its licence.

## Results

| Model | Average error (flow rate from 0 to 100) |
| --- | --- |
| Decision tree | 1.62 |
| Linear regression | 1.64 |
| KNN | 1.74 |

The results are very close. The decision tree was chosen because it converts easily to C++. The values on my website come from an earlier run: they differ by a few hundredths because the noise was drawn again.

## Limits

- **The flow rate to predict was calculated with a formula, not measured in a field.** The scores show how well the models reproduce this formula, not how well they water real crops.
- The rest of the ESP32 program (sensors, PID controller, screen, Blynk app) is not in this folder.
- The next step is to train the model with measurements from the prototype.
