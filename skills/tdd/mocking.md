# When to mock

Mock only at the **system boundaries**:

- external APIs (payment, email);
- time and randomness;
- the database, sometimes. Prefer a test database;
- the file system, sometimes.

Do not mock:

- your own classes and modules;
- an internal collaborator;
- what the project controls.

## Designing a boundary that is easy to mock

**Inject the dependencies.** Pass an external dependency as a parameter instead of creating it inside:

```typescript
// Easy to mock
function processPayment(order, paymentClient) {
  return paymentClient.charge(order.total);
}

// Hard to mock
function processPayment(order) {
  const client = new StripeClient(process.env.STRIPE_KEY);
  return client.charge(order.total);
}
```

**Prefer one function per operation to a generic call.** Write one function for each external operation, not a single function that branches on its arguments:

```typescript
// GOOD: each function is mocked on its own
const api = {
  getUser: (id) => fetch(`/users/${id}`),
  getOrders: (userId) => fetch(`/users/${userId}/orders`),
  createOrder: (data) => fetch("/orders", { method: "POST", body: data }),
};

// BAD: the mock must branch on the called address
const api = {
  fetch: (endpoint, options) => fetch(endpoint, options),
};
```

With one function per operation, each mock returns a single shape, the test setup has no branch, and the test shows which operations it exercises.
