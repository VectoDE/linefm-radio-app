# config/

German original: [README.md](../../config/README.md).

Settings for building the app, one YAML file per topic, with a comment above every key. The repository holds examples (`*.example.yaml`), the station list (`stations.yaml`) and, once a profile exists, `trustpilot.yaml` (public identifiers only). To use one, copy an example file, remove `.example` from the name and fill it in. Real files stay local (`.gitignore`); if one is missing, the feature is off (without `trustpilot.yaml`, nothing shows Trustpilot).

Guide: [Configuration](configuration.md), station list: [Managing stations](managing-stations.md). Check with: `dart run tool/check_config.dart`. The German source of the guide is [CONFIGURATION.md](../CONFIGURATION.md).
