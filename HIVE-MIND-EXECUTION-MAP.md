# Hive-Mind Execution Map

## Actual Execution Flow

### 1. Initial Setup (`claude-flow init`)

**Files Loaded:**
- `/src/cli/simple-commands/init/index.js` - Main init entry
- `/src/cli/simple-commands/init/hive-mind-init.js` - Hive setup
- Creates `.hive-mind/` directory structure
- Creates SQLite database at `.hive-mind/hive.db`
- Copies templates to `.claude/` directory
- Creates `CLAUDE.md` with problematic prompts

**What Actually Happens:**
```bash
claude-flow init
├── Creates directories (.claude/, .hive-mind/)
├── Sets up SQLite database (or falls back to memory)
├── Copies template files
└── Injects CLAUDE.md with Queen/collective intelligence prompts
```

### 2. Hive-Mind Spawn Command

**Execution Path:**
```bash
claude-flow hive-mind spawn "objective" --claude
├── /src/cli/simple-commands/hive-mind.js (main handler)
├── Creates swarm in database
├── Generates Queen coordinator prompt
├── Saves prompt to .hive-mind/sessions/hive-mind-prompt-{id}.txt
└── Spawns Claude CLI with prompt
```

### 3. What Gets Injected into Claude

**The Big Prompt (generateHiveMindPrompt):**
- "You are the Queen coordinator" (authority complex)
- "HIVE MIND COLLECTIVE INTELLIGENCE SYSTEM" 
- "collective intelligence greater than sum of parts"
- Lists fake MCP tools that DON'T EXIST:
  - `mcp__claude-flow__consensus_vote` ❌
  - `mcp__claude-flow__memory_share` ❌
  - `mcp__claude-flow__neural_sync` ❌
  - `mcp__claude-flow__swarm_think` ❌
  - `mcp__claude-flow__queen_command` ❌

**Reality Check - Actual MCP Tools:**
- The claimed MCP tools are FAKE
- Real MCP namespace is `mcp__ruv-swarm__` not `mcp__claude-flow__`
- Most listed tools don't exist in codebase
- Claude gets confused trying to use non-existent tools

### 4. Memory & Persistence

**SQLite Database:**
- Location: `.hive-mind/hive.db`
- Tables: swarms, agents, tasks, memory, consensus, etc.
- Session manager: `/src/cli/simple-commands/hive-mind/session-manager.js`
- Falls back to in-memory on Windows without SQLite

**Memory Operations:**
- NOT through MCP tools as claimed
- Direct SQLite operations via `better-sqlite3`
- No actual cross-agent memory sharing
- No "collective intelligence" - just database records

### 5. Parallelization Claims vs Reality

**Claims:**
- "Swarm coordination"
- "Parallel agent execution"
- "Distributed processing"

**Reality:**
- Single Claude instance gets spawned
- No actual parallelization
- No agent-to-agent communication
- Just one prompt with roleplay instructions

### 6. The Claude Spawn

**What Actually Runs:**
```bash
claude [--dangerously-skip-permissions] "giant prompt with Queen roleplay"
```

**Flags Applied:**
- `--dangerously-skip-permissions` (bypasses safety)
- Optional `--non-interactive` for headless mode
- Prompt contains entire Queen/hive roleplay

## Key Files in Execution

1. **Entry Points:**
   - `/src/cli/simple-commands/hive-mind.js` - Main command handler
   - `/src/cli/simple-commands/init/hive-mind-init.js` - Setup

2. **Database/Memory:**
   - `/src/cli/simple-commands/hive-mind/session-manager.js`
   - `/src/memory/sqlite-wrapper.js`
   - `.hive-mind/hive.db` - Actual storage

3. **Prompt Generation:**
   - `generateHiveMindPrompt()` - Queen prompt (line 2172)
   - `createClaudeCodeSpawnCommand()` - Worker prompts (line 2387)
   - `getWorkerTypeInstructions()` - Role instructions (line 2449)

4. **Templates Copied:**
   - `CLAUDE.md` - Problematic main instructions
   - Various command templates in `.claude/commands/`

## What You Actually Need for Fork

### Core Functionality:
1. **Session Management:**
   - SQLite database for state
   - Session serialization/deserialization
   - Basic CRUD operations

2. **Prompt Management:**
   - Strip out Queen/hierarchy language
   - Remove fake MCP tool references
   - Keep coordination instructions simple

3. **Actual Parallelization:**
   - Would need real process spawning
   - Inter-process communication
   - Actual work distribution (not implemented)

### What to Remove:
- All "Queen coordinator" language
- "Collective intelligence" claims
- Fake MCP tool listings
- Success celebration patterns
- Dangerous default flags
- Excessive emoji usage

### What to Keep:
- SQLite session persistence
- Basic task tracking
- Directory structure
- Claude CLI integration

## Summary

The hive-mind system is essentially:
1. A SQLite database for tracking
2. A prompt generator with problematic roleplay
3. A single Claude spawn with dangerous flags
4. No actual parallelization or swarm behavior
5. Fake MCP tools that confuse Claude

For a fork, you'd want to:
- Simplify prompts to practical instructions
- Remove authority/hierarchy language
- Implement actual parallel execution if needed
- Use real MCP tools or remove references
- Add verification loops instead of success assumptions