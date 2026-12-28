# Windows11-Setup

[Français](#français)

## English

Install a small, explicit Chocolatey package set on a fresh Windows 11 computer.

### Installed packages

- `vlc`
- `adobereader`
- `temurin21jre`
- `anydesk.install`
- `linkus-desktop-client`

Chocolatey resolves the current package versions from the sources configured on the computer. This repository does not pin versions and never runs `choco upgrade all`.

### Requirements

- Windows 11 x64
- An administrator account
- An Internet connection
- Windows PowerShell 5.1 (included with Windows 11)

### Usage

1. Open the [GitHub repository](https://github.com/kedf/Windows11-Setup).
2. Select **Code > Download ZIP**.
3. Extract the ZIP completely.
4. Double-click `setup.bat`.
5. Approve the User Account Control prompt.
6. Review the result in the console. Logs are written to the local `logs` folder.

Each package is displayed and installed separately with live Chocolatey output. A dedicated Chocolatey log is created for every package, and each package installation is limited to 15 minutes.

You can run the setup again. Chocolatey leaves packages that are already installed in place.

### What the setup does

1. Checks for Windows 11 x64 and administrator privileges.
2. Installs Chocolatey from the official `https://community.chocolatey.org/install.ps1` endpoint when it is missing.
3. Installs only the packages declared in `packages.config`.
4. Sets the lid-close action to **Do nothing** when the computer is plugged in (AC power).
5. Reports errors and manual restart requirements without restarting Windows automatically.

The launcher uses `-ExecutionPolicy Bypass` only for its child PowerShell processes. It does not change the permanent PowerShell execution policy. This process-scoped option allows scripts extracted from a browser-downloaded ZIP to run.

### What the setup does not do

- It does not modify Windows settings or the registry, apart from the lid-close action on AC power described in [Power settings](#power-settings).
- It does not install Git or clone another repository.
- It does not use `Win10-Initial-Setup-Script`.
- It does not remove Windows applications or features.
- It does not configure unattended AnyDesk access.
- It does not restart Windows automatically.

### Power settings

Closing the lid suspends a laptop by default. The setup sets the lid-close action to **Do nothing** when the computer is plugged in (AC power):

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setactive SCHEME_CURRENT
```

Only the AC value of the active power scheme is written. The battery (DC) action is never touched, and Windows still turns the display off when the lid closes. The step is skipped when the value is already `Do nothing`, and on computers without a battery (desktops) the lid-close action is left untouched.

To restore the Windows default (AC: sleep):

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setactive SCHEME_CURRENT
```

### Exit codes

| Code | Meaning |
|---:|---|
| `0` | Setup completed successfully |
| `10` | Unsupported system, missing file, or invalid manifest |
| `11` | Administrator elevation was refused or failed |
| `20` | Chocolatey bootstrap failed |
| `30` | Package installation failed |
| `40` | Power settings could not be applied |
| `3010` | Setup succeeded and a manual restart is required |

---

## Français

Installe une petite liste explicite de paquets Chocolatey sur un nouveau poste Windows 11.

### Logiciels installés

- `vlc`
- `adobereader`
- `temurin21jre`
- `anydesk.install`
- `linkus-desktop-client`

Chocolatey récupère les versions courantes depuis les sources configurées sur le poste. Ce dépôt ne fixe aucune version et n’exécute jamais `choco upgrade all`.

### Prérequis

- Windows 11 x64
- Un compte administrateur
- Une connexion Internet
- Windows PowerShell 5.1 (inclus avec Windows 11)

### Utilisation

1. Ouvrir le [dépôt GitHub](https://github.com/kedf/Windows11-Setup).
2. Choisir **Code > Download ZIP**.
3. Extraire complètement le ZIP.
4. Double-cliquer sur `setup.bat`.
5. Accepter la demande du contrôle de compte utilisateur.
6. Consulter le résultat dans la console. Les journaux sont écrits dans le dossier local `logs`.

Chaque paquet est affiché et installé séparément avec la sortie Chocolatey en direct. Un journal Chocolatey dédié est créé pour chaque paquet et chaque installation est limitée à 15 minutes.

Le setup peut être relancé. Chocolatey laisse en place les paquets déjà installés.

### Ce que fait le setup

1. Vérifie Windows 11 x64 et les droits administrateur.
2. Installe Chocolatey depuis l’adresse officielle `https://community.chocolatey.org/install.ps1` s’il est absent.
3. Installe uniquement les paquets déclarés dans `packages.config`.
4. Règle l’action du capot sur **Ne rien faire** lorsque le poste est branché sur secteur (AC).
5. Signale les erreurs et les besoins de redémarrage manuel sans redémarrer Windows automatiquement.

Le lanceur utilise `-ExecutionPolicy Bypass` uniquement pour ses processus PowerShell enfants. Il ne modifie pas la politique d’exécution PowerShell permanente. Cette option limitée au processus permet d’exécuter les scripts extraits d’un ZIP téléchargé depuis un navigateur.

### Ce que le setup ne fait pas

- Il ne modifie ni les réglages Windows ni le registre, hormis l’action du capot sur secteur décrite dans [Réglages d’alimentation](#réglages-dalimentation).
- Il n’installe pas Git et ne clone aucun autre dépôt.
- Il n’utilise pas `Win10-Initial-Setup-Script`.
- Il ne supprime aucune application ou fonctionnalité Windows.
- Il ne configure pas d’accès AnyDesk sans surveillance.
- Il ne redémarre pas Windows automatiquement.

### Réglages d’alimentation

Par défaut, fermer le capot met un ordinateur portable en veille. Le setup règle l’action du capot sur **Ne rien faire** lorsque le poste est branché sur secteur (AC) :

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setactive SCHEME_CURRENT
```

Seule la valeur secteur du schéma d’alimentation actif est écrite. La valeur batterie (DC) n’est jamais modifiée et Windows éteint toujours l’écran à la fermeture du capot. L’étape est ignorée si la valeur vaut déjà « Ne rien faire » et, sur un poste sans batterie (fixe), l’action du capot n’est pas touchée.

Pour rétablir le comportement Windows par défaut (secteur : veille) :

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setactive SCHEME_CURRENT
```

### Codes de sortie

| Code | Signification |
|---:|---|
| `0` | Installation terminée avec succès |
| `10` | Système non pris en charge, fichier absent ou manifeste invalide |
| `11` | Élévation administrateur refusée ou impossible |
| `20` | Échec de l’installation initiale de Chocolatey |
| `30` | Échec de l’installation des paquets |
| `40` | Impossible d’appliquer les réglages d’alimentation |
| `3010` | Installation réussie et redémarrage manuel nécessaire |

## License / Licence

[MIT](LICENSE)
