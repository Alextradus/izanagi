# Good and bad tests

## Good tests

A good test goes through the real interfaces, without mocking an internal part.

```typescript
// GOOD: tests an observable behaviour
test("the user can check out a valid basket", async () => {
  const cart = createCart();
  cart.add(product);
  const result = await checkout(cart, paymentMethod);
  expect(result.status).toBe("confirmed");
});
```

It has these traits:

- it tests a behaviour that matters to the user or the caller;
- it only uses the public API;
- it survives an internal rewrite;
- its name says what the code does, not how;
- it carries one logical assertion.

## Bad tests

### Testing an implementation detail

```typescript
// BAD: tests an implementation detail
test("checkout calls paymentService.process", async () => {
  const mockPayment = jest.mock(paymentService);
  await checkout(cart, payment);
  expect(mockPayment.process).toHaveBeenCalledWith(cart.total);
});
```

The signs:

- it mocks an internal collaborator;
- it tests a private method;
- it checks a number or an order of calls;
- it breaks during a rewrite with no change of behaviour;
- its name says how the code works, not what it does;
- it checks through a means outside the interface.

```typescript
// BAD: goes around the interface to check
test("createUser writes to the database", async () => {
  await createUser({ name: "Alice" });
  const row = await db.query("SELECT * FROM users WHERE name = ?", ["Alice"]);
  expect(row).toBeDefined();
});

// GOOD: checks through the interface
test("createUser makes the user retrievable", async () => {
  const user = await createUser({ name: "Alice" });
  const retrieved = await getUser(user.id);
  expect(retrieved.name).toBe("Alice");
});
```

### Tautological test

The expected value repeats the implementation, so the test passes by construction.

```typescript
// BAD: the expected value is recomputed the way the code computes it
test("calculateTotal adds up the lines", () => {
  const items = [{ price: 10 }, { price: 5 }];
  const expected = items.reduce((sum, i) => sum + i.price, 0);
  expect(calculateTotal(items)).toBe(expected);
});

// GOOD: the expected value is a known literal, independent of the code
test("calculateTotal adds up the lines", () => {
  expect(calculateTotal([{ price: 10 }, { price: 5 }])).toBe(15);
});
```

## An acceptance scenario

It crosses the product like the user, at the functional layer, and does not look inside.

```typescript
// GOOD: goes through the browser, like the user
test("the user checks out their basket and sees the confirmation", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "Add to basket" }).click();
  await page.getByRole("button", { name: "Check out" }).click();
  await expect(page.getByText("Order confirmed")).toBeVisible();
});
```

## A property

```python
# GOOD: the rule holds for any list, the expected value does not recompute the code
@given(st.lists(st.integers()))
def test_sorting_keeps_the_length(values):
    assert len(sort(values)) == len(values)
```
