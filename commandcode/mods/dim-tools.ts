import type {ModApi} from '@commandcode/harness';

const DIM = '\x1b[2m';
const RESET = '\x1b[0m';
const BADGE = '\x1b[48;2;89;69;177m\x1b[38;2;244;244;244m';
const UNBADGE = '\x1b[49m\x1b[39m';

const DIMMABLE = new Set(['shell_command', 'read_file', 'write_file', 'edit_file']);

function summarize(input: unknown): string {
	let text = '';
	if (typeof input === 'string') {
		text = input;
	} else {
		const i = (input ?? {}) as Record<string, unknown>;
		const command = typeof i.command === 'string' ? i.command : '';
		const args = Array.isArray(i.args) ? i.args.join(' ') : '';
		text = `${command} ${args}`.trim() || String(i.file_path ?? i.absolute_path ?? '');
	}
	return text.replace(/\s+/g, ' ').trim().slice(0, 160);
}

function firstLine(result: unknown): string {
	if (typeof result !== 'string') return '';
	const line = result.split('\n').find(l => l.trim());
	return line ? line.trim().slice(0, 120) : '';
}

export default function (cmd: ModApi) {
	cmd.hooks({presentRound: () => ({hideThinking: true})});

	cmd.ui.override('tool_row', ({toolName, displayName, input, status, result}) => {
		if (!DIMMABLE.has(toolName)) return undefined;
		const symbol = status === 'error' ? '\x1b[31m■\x1b[39m' : status === 'pending' ? '\x1b[33m→\x1b[39m' : '■';
		const head = `${DIM}${symbol} ${BADGE} ${displayName} ${UNBADGE} [${summarize(input)}]${RESET}`;
		const out = status === 'pending' ? '' : firstLine(result);
		return out ? [head, `${DIM}  └ ${out}${RESET}`] : [head];
	});
}
