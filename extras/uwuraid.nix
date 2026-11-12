{
    config,
    lib,
    pkgs,
    ...
}: let
    host = "100.97.47.81";
    shares = [
        "backup"
        "everything"
        "downloads"
        "media"
        # "isos"
        "photos"
        "virginia"
    ];
    where = share: "/mnt/uwuraid/${share}";
    units = suffix: lib.concatMapStringsSep " " (share: "mnt-uwuraid-${share}.${suffix}") shares;
in {
    age.secrets.uwuraid.file = ../secrets/uwuraid.age;
    systemd.mounts =
        map (share: {
            type = "cifs";
            what = "//${host}/${share}";
            where = where share;
            mountConfig = {
                Options = "_netdev,noserverino,nounix,nobrl,noperm,noauto,noatime,nosuid,nodev,async,rw,x-systemd.automount,x-systemd.requires=tailscaled.service,x-systemd.automount-idle-timeout=60,nofail,soft,credentials=${config.age.secrets.uwuraid.path},file_mode=0777,dir_mode=0777,vers=3.0,iocharset=utf8";
            };
        })
        shares;
    # not wantedBy anything: uwuraid-watch starts them only while the NAS is
    # reachable, since a dead autofs mountpoint breaks bwrap (steam, flatpak)
    systemd.automounts =
        map (share: {
            where = where share;
            automountConfig = {
                TimeoutIdleSec = "60";
                # DirectoryMode
            };
        })
        shares;

    systemd.services.uwuraid-watch = {
        description = "Enable uwuraid automounts only while the NAS is reachable";
        after = ["tailscaled.service"];
        path = [pkgs.bash pkgs.coreutils config.systemd.package];
        serviceConfig.Type = "oneshot";
        script = ''
            if timeout 3 bash -c '</dev/tcp/${host}/445' 2>/dev/null; then
                systemctl start ${units "automount"}
            else
                systemctl stop --no-block ${units "automount"} ${units "mount"}
                systemctl reset-failed ${units "mount"} || true
            fi
        '';
    };
    systemd.timers.uwuraid-watch = {
        wantedBy = ["timers.target"];
        timerConfig = {
            OnBootSec = "10s";
            OnUnitActiveSec = "30s";
        };
    };
}
