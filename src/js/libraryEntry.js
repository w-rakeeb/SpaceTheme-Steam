const key = Symbol.for('SpaceTheme.TopRight.Library');
if (!document[key]) {
    const ready = document.body ? Promise.resolve() : new Promise(resolve => {
        document.addEventListener('DOMContentLoaded', resolve, { once: true });
    });
    document[key] = ready.then(() => import('./libraryroot.custom.js')).catch(error => {
        delete document[key];
        console.error('[SpaceTheme] Library setup failed', error);
    });
}
