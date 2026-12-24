// The native host selects the wording when it bundles this local page.
declare const PEEK_WINDOWS: boolean

export const platform = PEEK_WINDOWS ? {
  computer: 'PC',
  menu: 'system tray',
  archive: 'Show Archive in File Explorer',
  browsers: 'Edge or Chrome',
  offline: 'Reopen Peek from the Windows Start menu, then try again.',
  reminders: 'If Windows can’t report lid state, you can still start a Peek manually.'
} : {
  computer: 'Mac',
  menu: 'menu bar',
  archive: 'Show Archive in Finder',
  browsers: 'Chrome or Safari',
  offline: 'Reopen Peek.app on your Mac, then try again.',
  reminders: ''
}
