# Self-Healing Vote Platform (Lite)

Infrastructure-as-Code repository for deploying the Vote Platform on two Ubuntu 24.04 VMs (`app01` and `backup01`).

## Topology

| Host     | IP            | Role                                      |
|----------|---------------|-------------------------------------------|
| app01    | 192.168.56.10 | LVM, Docker Compose stack, backup timers  |
| backup01 | 192.168.56.20 | Restricted `rrsync` backups, 7-copy prune |

Host-side `/etc/hosts` maps `vote.lab` and `result.lab` to `192.168.56.10`.

## Manual LVM Setup on `app01` (Part A)

Executed once on the empty 10 GB disk `/dev/sdb` before installing Docker:

```bash
sudo pvcreate /dev/sdb
sudo vgcreate vg_data /dev/sdb
sudo lvcreate -L 5G -n lv_docker vg_data
sudo lvcreate -L 2G -n lv_pgdata vg_data

sudo mkfs.ext4 /dev/vg_data/lv_docker
sudo mkfs.ext4 /dev/vg_data/lv_pgdata
sudo mkdir -p /var/lib/docker /srv/pgdata

DOCKER_UUID=$(sudo blkid -s UUID -o value /dev/vg_data/lv_docker)
PGDATA_UUID=$(sudo blkid -s UUID -o value /dev/vg_data/lv_pgdata)
echo "UUID=$DOCKER_UUID /var/lib/docker ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
echo "UUID=$PGDATA_UUID /srv/pgdata ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab

sudo systemctl daemon-reload
sudo mount -a
sudo findmnt --verify
```

## Deploy / Verify with Ansible (Part D)

Run from inside `ansible/` so `ansible.cfg` is picked up automatically:

```bash
cd ansible
ansible-playbook site.yml -K
```

Re-running the playbook completes with `changed=0 unreachable=0 failed=0` on both `app01` and `backup01`.

## Backup & Restore (Part C)

- Daily backup on `app01`: `vote-backup.timer` (`02:30`), log in `/var/log/vote-backup.log`.
- Manual backup: `sudo /usr/local/sbin/vote-backup.sh`
- Restore latest backup: `sudo /usr/local/sbin/vote-restore.sh latest`
- Daily pruning on `backup01`: `vote-prune.timer` (`03:00`, keeps 7 newest backups in `/srv/backups/vote`).
