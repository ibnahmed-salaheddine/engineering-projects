using UnityEngine;
using M2MqttUnity;
using uPLibrary.Networking.M2Mqtt.Messages;
using System.Text;

public class MQTTMotorController : M2MqttUnityClient
{
    public MotorController motor;

    public string topic = "unity/vitesse";

    protected override void Start()
    {
        brokerAddress = "localhost";
        brokerPort = 1883;

        autoConnect = true;

        base.Start();
    }

    protected override void SubscribeTopics()
    {
        client.Subscribe(new string[] { topic }, new byte[] { MqttMsgBase.QOS_LEVEL_AT_LEAST_ONCE });
    }

    protected override void DecodeMessage(string topic, byte[] message)
    {
        string msg = Encoding.UTF8.GetString(message);

        int speed;

        if (int.TryParse(msg, out speed))
        {
            if (speed == 100)
                motor.StartSpeed1();
            else if (speed == 300)
                motor.StartSpeed2();
            else if (speed == 600)
                motor.StartSpeed3();
            else if (speed == 0)
                motor.StopMotor();
        }
    }
}