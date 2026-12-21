import { test, expect } from '@playwright/test';

test('a cart can be checked out', async ({ page }) => {
  await page.goto(`${process.env.BASE_URL}/cart`);
  await page.getByRole('button', { name: 'Checkout' }).click();
  await expect(page.getByText('Order placed')).toBeVisible();
});
