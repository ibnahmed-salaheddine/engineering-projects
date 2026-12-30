using UnityEngine;

public class ClickOutsideHide : MonoBehaviour
{
    public InfoPanelManager manager;

    void Update()
    {
        if (Input.GetMouseButtonDown(0))
        {
            Ray ray = Camera.main.ScreenPointToRay(Input.mousePosition);
            RaycastHit hit;

            if (!Physics.Raycast(ray, out hit))
            {
                manager.HideInfo();
            }
        }
    }
}