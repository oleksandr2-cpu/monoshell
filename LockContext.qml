import QtQuick
import Quickshell
import Quickshell.Services.Pam

Scope {
    id: root

    signal unlocked()
    signal failed()

    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property string errorMessage: ""

    onCurrentTextChanged: {
        showFailure = false;
        errorMessage = "";
    }

    function reset() {
        currentText = "";
        unlockInProgress = false;
        showFailure = false;
        errorMessage = "";
    }

    function tryUnlock() {
        if (root.unlockInProgress) return;
        if (root.currentText === "") {
            showFailure = true;
            errorMessage = "Password required";
            return;
        }

        root.unlockInProgress = true;
        root.showFailure = false;
        root.errorMessage = "";
        pam.start();
    }

    PamContext {
        id: pam

        // Use a custom pam config shipped with the shell.
        configDirectory: Quickshell.shellDir + "/pam"
        config: "password.conf"

        onPamMessage: {
            if (this.responseRequired) {
                this.respond(root.currentText);
            }
        }

        onCompleted: result => {
            if (result == PamResult.Success) {
                root.reset();
                root.unlocked();
            } else {
                root.currentText = "";
                root.showFailure = true;
                root.errorMessage = "Incorrect password";
                root.unlockInProgress = false;
            }
        }
    }
}
