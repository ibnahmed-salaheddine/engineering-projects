# Digital twin of an asynchronous motor

Unity scripts of a 3D motor that follows the speed given by a Siemens S7-1500 PLC.

```
S7-1500 (PLCSIM Advanced)  <->  Node-RED  <->  MQTT (Mosquitto)  <->  Unity
```

## Files

| Script | What it does |
| --- | --- |
| `MQTTMotorController.cs` | Receives the speed on the topic `unity/vitesse` ("speed") and applies it |
| `MotorController.cs` | Turns the rotor: three speeds, stop and emergency stop |
| `ButtonAction.cs` | Links each button of the 3D scene to a command |
| `SelectableObject.cs` | Shows the characteristics of a part when it is clicked |
| `InfoPanelManager.cs` | Opens, places and closes the information panel |
| `ClickOutsideHide.cs` | Closes the panel after a click outside the motor |
| `AxisRotation.cs` | Simple constant rotation of an axis |

Messages accepted on the topic: `100`, `300`, `600` (speed) and `0` (stop).

## Use them

1. Create a Unity 3D project with TextMeshPro.
2. Add the [M2MqttUnity](https://github.com/gpvigano/M2MqttUnity) library (MIT licence, not included here).
3. Copy the `Scripts` folder into `Assets` and attach the scripts to your objects.
4. Start an MQTT broker on `localhost:1883`.

## Limits

- Only the scripts are published: the Unity scene, the 3D model, the Node-RED flow and the TIA Portal project are not in this folder.
- The PLC is simulated, and the link uses a local broker without a password. A real installation would need authentication and encryption.
