const updateSection = document.createElement('section');
updateSection.className = 'st-theme-updates';
const heading = document.createElement('h3');
heading.className = 'SettingsDialogSubHeader';
heading.textContent = 'Theme updates';
const row = document.createElement('div');
row.className = 'st-theme-row';
const actions = document.createElement('div');
actions.className = 'st-theme-actions';
const update = document.createElement('button');
update.type = 'button';
update.className = 'DialogButton';
const indicator = document.createElement('span');
indicator.className = 'st-update-indicator';
indicator.setAttribute('aria-hidden', 'true');
indicator.textContent = '↻';
update.append(indicator, 'Check for updates');
const install = update.cloneNode(false);
install.textContent = 'Update';
install.hidden = true;
const updaterUrl = 'spacetheme-topright://update';
install.addEventListener('click', async () => {
    if (install.disabled) return;
    install.disabled = true;
    status.textContent = 'Opening the Windows updater…';
    try {
        const millennium = window.Millennium ?? window.opener?.Millennium;
        const opened = await millennium.callServerMethod('spacetheme-updater', 'OpenSpaceThemeUpdater', {});
        if (opened !== true && opened !== 'true') throw new Error('Windows could not open the updater');
        status.textContent = 'Continue in the SpaceTheme updater window.';
    } catch {
        status.textContent = 'Couldn’t open the Windows updater. Use the installer below or enter ' + updaterUrl + ' in Windows Run.';
        manual.open = true;
    } finally {
        install.disabled = false;
    }
});
const releases = document.createElement('a');
releases.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/latest';
releases.target = '_blank';
releases.rel = 'noopener noreferrer';
releases.textContent = 'Release notes';
const download = releases.cloneNode(false);
download.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/latest/download/SpaceTheme-Top-Right.zip';
download.textContent = 'Download installer ZIP';
const manual = document.createElement('details');
manual.className = 'st-update-manual';
const manualLabel = document.createElement('summary');
manualLabel.textContent = 'Manual installation';
manual.append(manualLabel, download, releases);
actions.append(update, install);
const status = document.createElement('p');
status.className = 'st-update-status';
status.setAttribute('role', 'status');
status.textContent = 'Get the latest version from GitHub.';
async function checkForUpdates() {
    if (update.getAttribute('aria-disabled') === 'true') return;
    update.setAttribute('aria-disabled', 'true');
    install.disabled = true;
    status.setAttribute('aria-busy', 'true');
    status.textContent = 'Checking GitHub for updates…';
    const minimumLoadingTime = new Promise(resolve => setTimeout(resolve, 2000));
    let message;
    let action = 'Open updater';
    let current = false;
    try {
        const response = await fetch('https://api.github.com/repos/w-rakeeb/SpaceTheme-Steam/releases/latest', {
            credentials: 'omit', signal: AbortSignal.timeout(10000),
        });
        if (!response.ok) throw new Error('GitHub request failed');
        const release = await response.json();
        if (!/^v[\d.]+-top-right$/.test(release.tag_name)) throw new Error('Unexpected release tag');
        const installed = await fetch(new URL('../../metadata.json', import.meta.url), {
            credentials: 'omit', signal: AbortSignal.timeout(3000),
        }).then(result => result.ok ? result.json() : null).catch(() => null);
        const packagedRelease = 'v1.4.6-top-right';
        current = installed?.commit && /^[a-f0-9]{40}$/.test(release.target_commitish)
            ? installed.commit === release.target_commitish : release.tag_name === packagedRelease;
        message = current ? `Already up to date (${release.tag_name}).`
            : `Update available: ${release.tag_name}.`;
        action = 'Update';
    } catch {
        message = 'Steam couldn’t reach GitHub. Open the Windows updater or download the installer.';
    }
    await minimumLoadingTime;
    status.textContent = message;
    status.removeAttribute('aria-busy');
    install.textContent = action;
    install.hidden = current;
    install.disabled = false;
    update.removeAttribute('aria-disabled');
}
update.addEventListener('click', checkForUpdates);

const about = document.createElement('div');
about.className = 'st-theme-row st-theme-about';
const credit = document.createElement('div');
const creator = document.createElement('strong');
creator.textContent = 'Maintained by w-rakeeb';
const description = document.createElement('p');
description.textContent = 'Original theme by SpaceEnergy. Adds the header profile, shortcuts, and Downloads graph styling.';
credit.append(creator, description);
const github = releases.cloneNode(false);
github.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam';
github.setAttribute('aria-label', 'Top Right Edition on GitHub');
github.title = 'Top Right Edition on GitHub';
const icon = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
icon.setAttribute('viewBox', '0 0 16 16');
icon.setAttribute('aria-hidden', 'true');
const path = document.createElementNS(icon.namespaceURI, 'path');
path.setAttribute('d', 'M8 0a8 8 0 0 0-2.53 15.59c.4.07.55-.17.55-.38v-1.49c-2.23.49-2.7-.95-2.7-.95-.36-.92-.89-1.17-.89-1.17-.73-.5.06-.49.06-.49.8.06 1.22.83 1.22.83.72 1.22 1.87.87 2.33.67.07-.52.28-.87.51-1.07-1.78-.2-3.65-.89-3.65-3.95 0-.87.31-1.59.82-2.15-.08-.2-.35-1.02.08-2.12 0 0 .67-.21 2.2.82a7.67 7.67 0 0 1 4 0c1.53-1.03 2.2-.82 2.2-.82.43 1.1.16 1.92.08 2.12.51.56.82 1.28.82 2.15 0 3.07-1.87 3.75-3.66 3.95.29.25.55.74.55 1.49v2.18c0 .21.14.46.55.38A8 8 0 0 0 8 0Z');
icon.append(path);
github.append(icon);
about.append(credit, github);
const aboutHeading = heading.cloneNode(false);
aboutHeading.textContent = 'About Top Right Edition';
row.append(status, actions);
updateSection.append(heading, row, manual, aboutHeading, about);

let lastCheck = 0;

function showThemeUpdates() {
    const editor = document.querySelector('.MillenniumDesktopSidebar_Editor[data-theme-name="SpaceTheme for Steam"] .MillenniumDesktopSidebar_EditorContent');
    const shortcuts = Array.from(editor?.querySelectorAll('.SettingsDialogSubHeader, .DialogSubHeader') ?? [])
        .find(title => title.textContent.trim() === 'Header shortcuts');
    const pane = shortcuts?.closest('.DialogBody') ?? editor;
    if (shortcuts && updateSection.parentNode !== pane) {
        pane.append(updateSection);
        if (Date.now() - lastCheck > 60000) {
            lastCheck = Date.now();
            checkForUpdates();
        }
    }
    if (!shortcuts && updateSection.isConnected) updateSection.remove();

}

new MutationObserver(showThemeUpdates).observe(document.body, { childList: true, subtree: true, characterData: true });
showThemeUpdates();
