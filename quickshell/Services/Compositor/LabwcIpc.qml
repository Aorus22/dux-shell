import QtQuick
import Quickshell
import Quickshell.Io

// Client for labwc's action socket. One request per connection: labwc answers with
// at most one line and closes. Older labwc closes without a line after an action.
Scope {
    id: root

    readonly property string path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/labwc-action.sock"

    // The first subscription line arrives at once; labwc without "?subscribe" just hangs up
    property bool subscribed: false

    signal stateLine(string line)

    // callback(reply, error)
    function request(line, callback) {
        const connection = requestComponent.createObject(root, {
            line: line,
            callback: callback ?? null
        });
        connection.connected = true;
    }

    // callback(error), empty when labwc replied "ok"
    function command(line, callback) {
        request(line, (reply, error) => callback(reply === "ok" ? "" : (error || reply || "no reply from labwc")));
    }

    function subscribe() {
        subscriptionLoader.active = false;
        subscriptionLoader.active = true;
    }

    Component {
        id: requestComponent

        Socket {
            id: connection

            required property string line
            required property var callback
            property bool finished: false

            function finish(reply, error) {
                if (finished)
                    return;
                finished = true;
                timeout.stop();
                if (callback)
                    callback(reply, error);
                // Never disconnect by hand here: from inside its own signal handlers
                // that crashes Quickshell. The deferred delete closes the socket.
                connection.destroy();
            }

            path: root.path
            parser: SplitParser {
                onRead: reply => connection.finish(reply.trim(), "")
            }
            onConnectionStateChanged: {
                if (!connected) {
                    finish("", "");
                    return;
                }
                write(line + "\n");
                flush();
            }
            // Hanging up without a line is how older labwc ends a plain action
            onError: error => finish("", error === 1 /* QLocalSocket.PeerClosedError */ ? "" : "labwc socket error " + error)

            readonly property Timer timeout: Timer {
                interval: 3000
                running: true
                onTriggered: connection.finish("", "labwc did not answer")
            }
        }
    }

    Loader {
        id: subscriptionLoader
        active: false
        onLoaded: item.connected = true

        sourceComponent: Socket {
            path: root.path
            parser: SplitParser {
                onRead: line => {
                    root.subscribed = true;
                    root.stateLine(line);
                }
            }
            onConnectionStateChanged: {
                if (!connected) {
                    root.subscribed = false;
                    return;
                }
                write("?subscribe\n");
                flush();
            }
            onError: root.subscribed = false
        }
    }
}
