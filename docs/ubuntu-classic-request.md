# Classic confinement request for ai-first-pri

* **name**: ai-first-pri
* **description**: AI First Pri is a desktop companion for developers who work across multiple local coding-agent sessions. A small 3D classroom shows which projects need attention. Selecting a session brings the corresponding development workspace forward. Users can also opt in to previewing messages and sending replies through their existing client.
* **snapcraft**: We use snap pack with a [snap.yaml template](https://github.com/sanitor/ai_1st_pri/blob/6a5edbf/apps/desktop/linux/snap/snap.yaml) and a [Linux packager](https://github.com/sanitor/ai_1st_pri/blob/6a5edbf/scripts/package-3d-linux.py).
* **upstream**: https://github.com/sanitor/ai_1st_pri
* **upstream-relation**: I maintain the upstream project and am publishing its official snap.
* **supported-category**: The closest fit is tools for local, non-root, user-driven switching between development workspaces. AI First Pri switches among sessions managed by the user's installed coding tools. The tools themselves run the agents.
* **reasoning**: The primary integration uses the host Orca IDE CLI to query live workspaces and target a specific session. The CLI belongs to the installed client, with its own version, configuration and local IPC. It may be installed under /opt/Orca or in a per-user location. Bundling another copy or opening a file through a portal does not provide that live session integration. Other supported clients use local session files or loopback endpoints. Window activation uses desktop integration, including an optional user-installed GNOME extension on Wayland.

We tested the actual Linux discovery code on Ubuntu 24.04 with a harmless fixture at `/opt/Orca/resources/bin/orca-ide`. With home, desktop, desktop-legacy, x11, wayland and network connected, the strict probe could not see the fixture. The classic probe located and executed it. [Reproducer](https://github.com/sanitor/ai_1st_pri/blob/6a5edbf/scripts/test-snap-confinement.sh) and [CI run](https://github.com/sanitor/ai_1st_pri/actions/runs/52662193678). File read access alone would not provide execution of the user's installed CLI in its host environment.

**Privacy**: AI First Pri is entirely on-device. We collect no user information, telemetry or session content. There is no AI First Pri account or backend. Session processing and preferences stay local. When users explicitly send a reply, it goes to their selected local client, which may independently contact its own service provider. Snap updates are managed by snapd.

- [x] I understand that strict confinement is generally preferred over classic.
- [x] I have tried the existing interfaces listed above under strict confinement.

Would you please review this request for classic confinement? If there is a supported confined way to invoke the installed client's session API through its host CLI, I would welcome guidance.
