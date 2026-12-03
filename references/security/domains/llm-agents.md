# Domain: llm-agents

## When it applies

The project builds prompts, calls a model, runs an agent with tools, serves or consumes an MCP server, keeps a model's memory, or acts on a model's output. A Claude Code plugin is one: its skills and agents are prompts, and its scripts act on their output. A prompt injection alone is not a finding: the finding is the code that lets injected text reach another principal's context, an authority, or a sink.

## Classes

- `indirect-prompt-injection` **Injection through ingested content.** A document, an issue, a web page, a file or a tool result written by a third party enters the context of another principal's session, and a capability of that session acts on it.
- `context-bleed` **Context bleed across sessions or tenants.** History, retrieval results, embeddings or a prompt cache are keyed too broadly, so one user's content reaches another user's context.
- `memory-poisoning` **Persistent memory poisoning.** Content from a lower-trust source is saved into a memory or a rule file that later steers another task, user or privileged session.
- `prompt-role-confusion` **Prompt role confusion.** Untrusted text is concatenated so that it passes for a system message, a prior turn, a tool result or a policy.
- `tool-argument-injection` **Tool argument reaching a sink.** An argument the model produces reaches a shell, a query, a file path or a URL fetch without the tool's handler validating it.
- `confused-deputy-agent` **Agent with more authority than its requester.** The agent acts with a service identity or a broad token, and the tool does not check that the requesting user may do that action on that resource.
- `unbound-approval` **Approval not bound to the action.** A user approves one action, and a different or modified action runs, or an approval given once covers later actions it did not name.
- `subagent-trust-inheritance` **Sub-agent or MCP trust inheritance.** A sub-agent, an MCP server or a tool description gets the parent's tools, secrets or permissions without a narrower grant.
- `unsafe-model-output` **Model output rendered or executed.** Model output reaches HTML, Markdown with links or images, a shell or an `eval` without the escaping that untrusted input would get.
- `context-secret-extraction` **Secret in the model's context.** A key, a token or another user's data is placed in a prompt the requester can make the model repeat.
