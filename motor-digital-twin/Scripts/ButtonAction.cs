using UnityEngine;

public class ButtonAction : MonoBehaviour
{
    public MotorController motor;
    public int action;

    void OnMouseDown()
    {
        switch (action)
        {
            case 1:
                motor.StartSpeed1();
                break;

            case 2:
                motor.StartSpeed2();
                break;

            case 3:
                motor.StartSpeed3();
                break;

            case 4:
                motor.StopMotor();
                break;

            case 5:
                motor.EmergencyStop();
                break;
        }
    }
}