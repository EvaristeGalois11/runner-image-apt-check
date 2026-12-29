// Stands in for the action: starts a long command in the sandbox and waits for it.
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
const work = mkdtempSync(`${process.env.RUNNER_TEMP ?? '/tmp'}/stopped-`)
spawn(`${import.meta.dirname}/../sandbox.sh`, [work, '--', '/usr/bin/sleep', process.argv[2] ?? '4712'], { stdio: 'inherit' })
