const updateSection = document.createElement('section');
updateSection.className = 'st-theme-updates';
const heading = document.createElement('h3');
heading.className = 'SettingsDialogSubHeader';
heading.textContent = 'Theme updates';
const actions = document.createElement('div');
const update = document.createElement('button');
update.type = 'button';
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
actions.append(update, releases);
const status = document.createElement('p');
status.className = 'st-update-status';
status.setAttribute('role', 'status');
status.textContent = 'Checks GitHub for the latest release. You confirm before Steam restarts.';
update.addEventListener('click', () => {
    if (update.getAttribute('aria-disabled') === 'true') return;
    update.setAttribute('aria-disabled', 'true');
    status.textContent = 'Opening the Windows updater…';
    window.setTimeout(() => {
        update.removeAttribute('aria-disabled');
        status.textContent = 'Continue in the updater window. If it didn’t open, use Release notes.';
    }, 1600);
    window.location.href = 'spacetheme-topright://update';
});

const about = document.createElement('div');
about.className = 'st-theme-about';
const credit = document.createElement('div');
const creator = document.createElement('strong');
creator.textContent = 'Top Right Edition by w-rakeeb';
const description = document.createElement('p');
description.textContent = 'Based on SpaceTheme by SpaceEnergy. Adds the header profile, shortcuts, and a clearer Downloads graph.';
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
updateSection.append(heading, status, actions, about);

function showThemeUpdates() {
    const editor = document.querySelector('.MillenniumDesktopSidebar[data-focused-item-type="THEME"] .MillenniumDesktopSidebar_EditorContent');
    const shortcuts = Array.from(editor?.querySelectorAll('.SettingsDialogSubHeader, .DialogSubHeader') ?? [])
        .find(title => title.textContent.trim() === 'Header shortcuts');
    const pane = shortcuts?.closest('.DialogBody') ?? editor;
    if (shortcuts && updateSection.parentNode !== pane) pane.append(updateSection);
    if (!shortcuts && updateSection.isConnected) updateSection.remove();

    if (!editor) return;
    for (const menu of document.querySelectorAll('.DialogMenuPosition.visible ._DialogInputContainer')) {
        const tabs = Array.from(menu.querySelectorAll('._2oAiZidGyUxL-hfupFDQ2m'));
        const custom = tabs.find(item => item.textContent.trim() === 'Top Right Edition');
        if (custom && tabs.some(item => item.textContent.trim() === 'General')) {
            custom.parentElement.classList.add('st-edition-tab-list');
            custom.classList.add('st-edition-tab-last');
        }
    }
}

new MutationObserver(showThemeUpdates).observe(document.body, { childList: true, subtree: true });
showThemeUpdates();
