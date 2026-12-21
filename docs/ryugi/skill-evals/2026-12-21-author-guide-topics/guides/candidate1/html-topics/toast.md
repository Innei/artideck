## Toast

`window.ryugiToast` is available after `ryugi-ui:ready`; a page without other components opts in with `<meta name="ryugi-ui" content="1">`.

```js
document.getElementById('save').addEventListener('click', async () => {
  try {
    await saveDraft();
    window.ryugiToast.success({ id: 'save-result', title: 'Saved' });
  } catch {
    window.ryugiToast.error({ id: 'save-result', title: 'Save failed', description: 'Try again.' });
  }
});
```

Methods: `success`, `error`, `info`, `warning`, `loading`, each taking a message string or `{ title, description, id, duration }` (text, not HTML). A stable `id` refreshes one toast instead of stacking copies. Duration defaults to 5000ms; `duration: 0` and `loading` stay until closed. Calls return `{ id, close() }`; `ryugiToast.dismiss(id)` closes one, `dismiss()` all. Toasts are not restored on rewrite.
