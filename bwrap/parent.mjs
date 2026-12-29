// Stands in for the action: starts a long command in the sandbox and waits for it.
import { spawn } from 'node:child_process'
const [, , work, seconds] = process.argv
spawn(`${import.meta.dirname}/sandbox.sh`, [work, '--', '/usr/bin/sleep', seconds], { stdio: 'inherit' })
