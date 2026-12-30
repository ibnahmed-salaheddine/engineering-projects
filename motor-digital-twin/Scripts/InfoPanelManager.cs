using UnityEngine;
using TMPro;

public class InfoPanelManager : MonoBehaviour
{
    public GameObject infoPanel;
    public RectTransform infoPanelRect;
    public TextMeshProUGUI infoText;

    void Start()
    {
        infoPanel.SetActive(false);
    }

    public void ShowInfo(string message, Vector3 worldPosition)
    {
        infoText.text = message;

        infoPanel.SetActive(true);

        Vector3 screenPos =
            Camera.main.WorldToScreenPoint(worldPosition);

        infoPanelRect.position =
            screenPos + new Vector3(220f, 80f, 0f);
    }

    public void HideInfo()
    {
        infoPanel.SetActive(false);
    }
}