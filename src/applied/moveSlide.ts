export function moveSlide(action: () => void) {
  const url = new URL(location.href);
  if (url.searchParams.has('step')) {
    url.searchParams.delete('step');
    window.history.replaceState(window.history.state, '', url);
  }
  action();
}
