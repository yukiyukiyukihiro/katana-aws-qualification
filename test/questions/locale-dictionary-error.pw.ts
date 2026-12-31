import { expect, test } from '@playwright/test';
import { messages } from '../../src/messages';
import { acceptTermsIfNeeded } from '../progress/course';

test('offline language switch preserves an unsaved guest answer', async ({ page, context }) => {
  const errors: string[] = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => {
    if (message.type() === 'error' && message.text().includes('use()')) errors.push(message.text());
  });
  await page.goto('/ja/study/clf-c02/?mode=study');
  await page.getByRole('button', { name: messages.ja.cookieNecessary, exact: true }).click();
  await acceptTermsIfNeeded(page);
  await page.getByRole('combobox', { name: '出題方法', exact: true }).selectOption('0');
  await page.getByRole('button', { name: '学習を始める', exact: true }).click();
  const prompt = page.locator('.prompt');
  await expect(prompt).toBeVisible();
  const original = await prompt.innerText();
  const choice = page.locator('input[name=answer]').first();
  await choice.check();
  const answer = await choice.inputValue();
  const url = page.url();
  const savedLocale = () => page.evaluate(() => localStorage.getItem('katana-site-locale'));
  const before = await savedLocale();

  await context.setOffline(true);
  try {
    await page.locator('#site-locale').selectOption('fr');
    await expect(page.getByRole('alert')).toBeVisible();
  } finally {
    await context.setOffline(false);
  }
  await expect(page).toHaveURL(url);
  expect(await savedLocale()).toBe(before);
  await expect(page.locator('#site-locale')).toHaveValue('ja');
  await expect(prompt).toHaveText(original);
  await expect(page.locator(`input[name=answer][value="${answer}"]`)).toBeChecked();
  await page.locator('#site-locale').selectOption('fr');
  await expect(page.locator('html')).toHaveAttribute('lang', 'fr');
  await expect(page.getByRole('alert')).toHaveCount(0);
  await expect(page.locator(`input[name=answer][value="${answer}"]`)).toBeChecked();
  await page.locator('#site-locale').selectOption('en');
  await expect(page.locator('html')).toHaveAttribute('lang', 'en');
  expect(errors).toEqual([]);
  await expect(page.locator(`input[name=answer][value="${answer}"]`)).toBeChecked();
});
