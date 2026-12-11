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
const releases = document.createElement('a');
releases.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/latest';
releases.target = '_blank';
releases.rel = 'noopener noreferrer';
releases.textContent = 'Release notes';
const download = releases.cloneNode(false);
download.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/latest/download/SpaceTheme-Top-Right.zip';
download.textContent = 'Download installer';
actions.append(update, download, releases);
const status = document.createElement('p');
status.className = 'st-update-status';
status.setAttribute('role', 'status');
status.textContent = 'Get the latest version from GitHub.';
update.addEventListener('click', () => {
    if (update.getAttribute('aria-disabled') === 'true') return;
    update.setAttribute('aria-disabled', 'true');
    status.textContent = 'Opening the Windows updater…';
    window.setTimeout(() => {
        update.removeAttribute('aria-disabled');
        status.textContent = 'If Windows didn’t open the updater, download and extract the ZIP, then run Steam\\Install.cmd.';
    }, 1600);
    window.location.href = 'spacetheme-topright://update';
});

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
updateSection.append(heading, row, aboutHeading, about);

function showThemeUpdates() {
    const editor = document.querySelector('.MillenniumDesktopSidebar_Editor[data-theme-name="SpaceTheme for Steam"] .MillenniumDesktopSidebar_EditorContent');
    const shortcuts = Array.from(editor?.querySelectorAll('.SettingsDialogSubHeader, .DialogSubHeader') ?? [])
        .find(title => title.textContent.trim() === 'Header shortcuts');
    const pane = shortcuts?.closest('.DialogBody') ?? editor;
    if (shortcuts && updateSection.parentNode !== pane) pane.append(updateSection);
    if (!shortcuts && updateSection.isConnected) updateSection.remove();

    for (const menu of document.querySelectorAll('.DialogMenuPosition ._DialogInputContainer')) {
        const tabs = Array.from(menu.querySelectorAll('._2oAiZidGyUxL-hfupFDQ2m'));
        const custom = editor && tabs.some(item => item.textContent.trim() === 'General')
            ? tabs.find(item => item.textContent.trim() === 'Top Right Edition') : null;
        for (const item of menu.querySelectorAll('.st-edition-tab-last')) {
            if (item !== custom) {
                item.parentElement.classList.remove('st-edition-tab-list');
                item.classList.remove('st-edition-tab-last');
            }
        }
        if (custom && !custom.classList.contains('st-edition-tab-last')) {
            custom.parentElement.classList.add('st-edition-tab-list');
            custom.classList.add('st-edition-tab-last');
        }
    }
}

new MutationObserver(showThemeUpdates).observe(document.body, { childList: true, subtree: true, characterData: true });
showThemeUpdates();
