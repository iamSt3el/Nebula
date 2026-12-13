import Quickshell
import QtQuick
import qs.modules.settings
import qs.modules.services
import qs.modules.components.FileDrop

Scope {
    CenterPanel {
        name: "phone"
        open: Features.phone && GlobalStates.phoneOpen
        panelWidth: 440
        panelHeight: 720
        content: Component { PhonePanel { onClosed: GlobalStates.phoneOpen = false } }
        onDismissed: GlobalStates.phoneOpen = false
    }

    CenterPanel {
        name: "phoneFiles"
        open: Features.phone && GlobalStates.phoneBrowserOpen
        panelWidth: 1040
        panelHeight: 660
        content: Component {
            PhoneBrowser {
                onClosed: GlobalStates.phoneBrowserOpen = false
                onBack: {
                    GlobalStates.phoneBrowserOpen = false
                    GlobalStates.phoneOpen = true
                }
            }
        }
        onDismissed: GlobalStates.phoneBrowserOpen = false
    }
}
