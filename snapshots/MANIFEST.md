# Snapshots rejoués

Une ligne par démo d'époque rendue rejouable. Le snapshot est le code d'origine,
intact ; c3 (« reborn ») est le correctif minimal pour la rejouer avec des paquets figés.

| Démo | Snapshot (intact) | c3 (reborn) | Diff `snapshot..c3` | Base et paquets figés | Rejouer |
|---|---|---|---|---|---|
| demo2 — qemu-calypso, mode shunt (`CALYPSO_SHUNT_LEGIT`, `CALYPSO_BRIDGE=pont`), gr-gsm, SMS MO+MT, appel 600 | bbaranoff/qemu `5bce089` (RELEASE-0.1 au build d'époque, osmo_egprs `8303f98`, 2026-08-28 22:24 +0200) ; qemu-calypso `93c370d` | `main` archivé de bbaranoff/qemu = `bc14869`, arbre de `5bce089` ; `main` archivé de bbaranoff/qemu-calypso = `a7709f2`, mêmes 5 fichiers | **vide** : aucun patch QEMU nécessaire. Le portage tient dans le Dockerfile de démo (`demo2/build/Dockerfile.c3.diff`) : base et apt figés, clones épinglés, gnuradio natif + gr-gsm -c3 à la place du gist non épinglé, étapes de `Dockerfile.run` sans `git pull`. | `ubuntu:jammy-20260810@sha256:2edbbc5d…`, apt `snapshot.ubuntu.com/ubuntu/20260828T202404Z` ; gnuradio `3.10.1.1-2`, gr-osmosdr `0.2.3-5build2` (natifs), gr-gsm `1.0.0~20250607.git71e9630-c3` (bkerler `71e9630` + patch SCHBSIC) | `demo2/build/build.sh && demo2/run.sh` |
