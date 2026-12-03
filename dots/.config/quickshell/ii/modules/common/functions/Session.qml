pragma Singleton
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.compat

Singleton {
    id: root

    function closeAllWindows() {
        HyprlandData.windowList.map(w => w.pid).forEach(pid => {
            Quickshell.execDetached(["kill", pid]);
        });
    }

    function changePassword() {
        Quickshell.execDetached(["bash", "-c", `${Config.options.apps.changePassword}`]);
    }

    function lock() {
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function suspend() {
        Quickshell.execDetached(["bash", "-c", "systemctl suspend || loginctl suspend"]);
    }

    function logout() {
        closeAllWindows();
        // Scroll port: end the uwsm session (falls back to exiting the compositor directly),
        // same as wlogout's logout
        if (Hyprland.isMango) {
            logoutProc.running = true;
        } else {
            Quickshell.execDetached(["bash", "-c", "uwsm stop || scrollmsg exit"]);
        }
    }

    // mango: `uwsm stop`, else quit mango over its socket (mmsg may not be on PATH)
    Process {
        id: logoutProc
        command: ["bash", "-c", "uwsm stop"]
        onExited: (code, status) => {
            if (code !== 0)
                Mango.dispatch("quit");
        }
    }

    function launchTaskManager() {
        Quickshell.execDetached(["bash", "-c", `${Config.options.apps.taskManager}`]);
    }

    function hibernate() {
        Quickshell.execDetached(["bash", "-c", `systemctl hibernate || loginctl hibernate`]);
    }

    function poweroff() {
        closeAllWindows();
        Quickshell.execDetached(["bash", "-c", `systemctl poweroff || loginctl poweroff`]);
    }

    function reboot() {
        closeAllWindows();
        Quickshell.execDetached(["bash", "-c", `reboot || loginctl reboot`]);
    }

    function rebootToFirmware() {
        closeAllWindows();
        Quickshell.execDetached(["bash", "-c", `systemctl reboot --firmware-setup || loginctl reboot --firmware-setup`]);
    }
}
