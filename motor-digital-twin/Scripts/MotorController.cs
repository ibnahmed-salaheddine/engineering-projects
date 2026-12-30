using UnityEngine;

public class MotorController : MonoBehaviour
{
    public float speed = 0f;
    private bool isRunning = false;

    void Update()
    {
        if (isRunning)
        {
            transform.Rotate(0f, speed * Time.deltaTime, 0f);
        }
    }

    public void StartSpeed1()
    {
        speed = 100f;
        isRunning = true;
    }

    public void StartSpeed2()
    {
        speed = 300f;
        isRunning = true;
    }

    public void StartSpeed3()
    {
        speed = 600f;
        isRunning = true;
    }

    public void StopMotor()
    {
        isRunning = false;
    }

    public void EmergencyStop()
    {
        isRunning = false;
        speed = 0f;
    }
}

