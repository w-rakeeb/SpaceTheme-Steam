const updateSection = document.createElement('section');
updateSection.className = 'st-theme-updates';
const heading = document.createElement('h3');
heading.className = 'SettingsDialogSubHeader';
heading.textContent = 'Theme updates';
const actions = document.createElement('div');
const update = document.createElement('a');
update.href = 'spacetheme-topright://update';
update.textContent = 'Check and update from GitHub';
const releases = document.createElement('a');
releases.href = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/latest';
releases.target = '_blank';
releases.rel = 'noopener noreferrer';
releases.textContent = 'Open release page';
actions.append(update, releases);
updateSection.append(heading, actions);

function showThemeUpdates() {
    const editor = document.querySelector('.MillenniumDesktopSidebar[data-focused-item-type="THEME"] .MillenniumDesktopSidebar_EditorContent');
    const onCustomTab = Array.from(editor?.querySelectorAll('.SettingsDialogSubHeader, .DialogSubHeader') ?? [])
        .some(title => title.textContent.trim() === 'Header shortcuts');
    if (onCustomTab && updateSection.parentNode !== editor) editor.append(updateSection);
    if (!onCustomTab && updateSection.isConnected) updateSection.remove();
}

new MutationObserver(showThemeUpdates).observe(document.body, { childList: true, subtree: true });
showThemeUpdates();
