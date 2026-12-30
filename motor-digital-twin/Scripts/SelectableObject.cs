using UnityEngine;

public class SelectableObject : MonoBehaviour
{
    public InfoPanelManager manager;

    [TextArea(3, 10)]
    public string characteristics;

    void OnMouseDown()
    {
        manager.ShowInfo(
            characteristics,
            transform.position
        );
    }
}