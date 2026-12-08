<div align="center">

# Show Me The Key

> Fork of [dariogriffo/showmethekey-debian](https://github.com/dariogriffo/showmethekey-debian) (MIT); the original packaging is by Dario Griffo. Served at [deb.gaofn.xyz](https://deb.gaofn.xyz) for Debian 12 (bookworm) and 13 (trixie).

**Show keys you typed on screen.**

</div>

## About

Show Me The Key displays the keys you press in a floating window, for
screencasts, streams and tutorials. It reads key events through libinput
instead of the display server, so it works on every Wayland compositor as
well as on X11.

**Launch "Show Me The Key" from your application menu, or run
`showmethekey-gtk`.** Turn on the switch to show the floating keys window.
Reading `/dev/input` needs root, so the app starts its `showmethekey-cli`
backend through `pkexec` and polkit asks for an administrator password (it
is remembered for a few minutes).

On Wayland a window cannot place itself: drag the floating window where you
want it, and use your desktop's "Always on Top" / "Always on Visible
Workspace" window menu entries to pin it.

**[Read the documentation](https://github.com/AlynxZhou/showmethekey)**
