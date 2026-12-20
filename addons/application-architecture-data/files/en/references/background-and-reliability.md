# Background work and reliability

Start with the result the caller needs and the point at which it can be acknowledged. Prefer a synchronous operation when its work can finish within the caller's deadline and a single transaction can protect the required state. Consider background execution when work must survive a process exit, exceeds the request deadline, or needs independently managed retries. Name the component that owns each durable transition.

## Specify what can be repeated

- Choose the identity of a logical operation. Scope an idempotency key to the relevant caller or tenant and operation. Define what happens when the same key arrives with different inputs, how long the key remains valid, and what status or result an identical retry receives.
- Enforce the invariant at the shared write boundary. For example, reserve an operation once with a uniqueness constraint in the same transaction as its first state change. Account for concurrent requests and workers, duplicate delivery, and a worker that resumes after another worker has taken ownership.
- Set retryable conditions, backoff, an attempt or time limit, and the owner of unresolved work. Give each external side effect its own repetition rule. Use the same operation identity for a supported status lookup or provider idempotency key after a timeout. Reconcile an unknown outcome before repeating an effect when the provider cannot deduplicate it.

## Make recovery observable

Persist the state needed to distinguish completed, pending and failed steps after a restart. Represent uncertainty and partial success in the status returned to callers and operators. Define when work can continue, when to compensate a confirmed step, and when an operator must reconcile the result.

Consider a transactional outbox when a committed data change must reliably produce an event. Write the change and outbox record in one transaction, then publish separately. Define consumer deduplication and any ordering requirement because a publisher can deliver an event more than once. [AWS transactional outbox pattern](https://docs.aws.amazon.com/prescriptive-guidance/latest/cloud-design-patterns/transactional-outbox.html)

For the riskiest transition, exercise a failure after the write or external effect and before acknowledgment. Retry or redeliver under the operation's contract and check both the durable result and the number of effects. Include overlapping attempts when concurrency can break the invariant.
