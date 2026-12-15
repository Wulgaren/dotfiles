import type {ModApi} from '@commandcode/harness';

const TITLE_SYSTEM_PROMPT = `You are generating a short session title for a coding session based on the provided description.

The title must be:
- 1 to 3 words, no more
- Title Case (capitalize each major word)
- Free of punctuation, quotes, and trailing periods
- Free of unnecessary jargon (use technical terms only if essential)
- Clear enough to identify the task at a glance

Return only the title as a plain string, not JSON. Don't reason.

Example titles:
Retry Logic
Fix Parser Bug
Cleanup Unused Components`;

const MAX_EXCHANGE_CHARS = 1000;
const MAX_ATTEMPTS = 3;

function messageText(content: unknown): string {
	if (typeof content === 'string') return content;
	if (!Array.isArray(content)) return '';
	let out = '';
	for (const block of content) {
		if (!block || typeof block !== 'object') continue;
		const b = block as {type?: unknown; text?: unknown};
		if (b.type === 'text' && typeof b.text === 'string') out += b.text;
	}
	return out;
}

function describeExchange(messages: readonly unknown[]): string | null {
	let user = '';
	let assistant = '';
	for (const raw of messages) {
		if (!raw || typeof raw !== 'object') continue;
		const m = raw as {
			role?: unknown;
			content?: unknown;
			meta?: {isMeta?: unknown};
		};
		if (m.meta?.isMeta === true) continue;
		if (!user && m.role === 'user') {
			const text = messageText(m.content).trim();
			if (text) user = text.slice(0, MAX_EXCHANGE_CHARS);
		} else if (!assistant && m.role === 'assistant') {
			const text = messageText(m.content).trim();
			if (text) assistant = text.slice(0, MAX_EXCHANGE_CHARS);
		}
		if (user && assistant) break;
	}
	if (!user || !assistant) return null;
	return `User: ${user}\n\n---\n\nAssistant: ${assistant}`;
}

function cleanTitle(text: string): string {
	const line = text
		.split('\n')
		.map(l => l.trim())
		.find(Boolean);
	if (!line) return '';
	return line
		.replace(/^["']|["']$/g, '')
		.replace(/\s+/g, ' ')
		.trim()
		.slice(0, 80);
}

export default function (cmd: ModApi) {
	let generating = false;
	let done = false;
	let attempts = 0;

	const scheduleTitle = (messages: readonly unknown[]) => {
		if (done || generating || attempts >= MAX_ATTEMPTS) return;
		if (cmd.getSessionName()) {
			done = true;
			return;
		}
		const exchange = describeExchange(messages);
		if (!exchange) return;
		generating = true;
		attempts += 1;
		void (async () => {
			try {
				const result = await cmd.model.complete({
					system: TITLE_SYSTEM_PROMPT,
					prompt: `Session description:\n<description>${exchange}</description>\n\nGenerate the session title now.`,
					maxOutputTokens: 500,
				});
				if (!result.isAnswered) return;
				const title = cleanTitle(result.text);
				if (!title || done || cmd.getSessionName()) return;
				cmd.setSessionName(title);
				done = true;
			} catch {
				// retry on a later turn until the attempt cap
			} finally {
				generating = false;
			}
		})();
	};

	cmd.on('session_titled', () => {
		done = true;
	});

	cmd.hooks({
		onTurnEnd: ({state}) => {
			scheduleTitle(state.messages);
			return state;
		},
	});
}
