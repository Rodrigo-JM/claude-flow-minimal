# Minimal Claude-Flow Fork Implementation Plan

## Executive Summary

Create a minimal, sober fork of claude-flow focused on MCP server and hive-mind orchestration. Remove all fluff, fix problematic prompts, and keep only essential files for swarm coordination through SQLite and MCP tools.

## Core Functionality to Preserve

1. **MCP Server** for tool exposure to Claude
2. **SQLite database** for agent communication
3. **Memory system** for shared state
4. **Hive-mind spawn** command
5. **Consensus mechanisms** for collective decisions

## Files to Keep (Essential Only)

### 1. Core MCP Server (~10 files)
```
src/mcp/
├── mcp-server.js           # Main MCP server - MODIFY prompts
├── server.ts               # TypeScript server setup
├── tools.ts                # Tool definitions
└── index.ts                # MCP exports

src/memory/
├── sqlite-store.js         # SQLite memory storage - KEEP AS IS
├── enhanced-memory.js      # Memory management - KEEP AS IS
├── fallback-store.js       # Fallback for no SQLite
└── sqlite-wrapper.js       # Database wrapper
```

### 2. Hive-Mind Core (~8 files)
```
src/cli/simple-commands/
├── hive-mind.js            # Main command - HEAVY MODIFICATIONS
└── hive-mind/
    ├── session-manager.js  # Session persistence - KEEP
    ├── core.js            # Core hive logic - MODIFY
    ├── memory.js          # Collective memory - KEEP
    ├── communication.js   # Agent messaging - KEEP
    └── mcp-wrapper.js     # MCP integration - KEEP

src/hive-mind/
├── consensus.js           # Voting mechanisms - KEEP AS IS (it's good!)
└── types.ts              # Type definitions
```

### 3. Database Schema (1 file)
```
src/db/
└── hive-mind-schema.sql   # All tables - KEEP AS IS
```

### 4. CLI Entry Points (~4 files)
```
src/cli/
├── simple-cli.js          # Main CLI entry - STRIP DOWN
├── node-compat.js         # Node compatibility layer
├── simple-commands/
│   └── init/
│       └── index.js       # Init command - MODIFY HEAVILY
└── command-registry.js    # Command registration - SIMPLIFY
```

### 5. Package Files
```
package.json               # Remove unused dependencies
package-lock.json          # Regenerate after cleanup
```

## Files to Delete (Not Needed)

### Bloat Categories:
- **All agent files** in `.agents/` - These are roleplay prompts
- **All template files** - Problematic prompt injections
- **All UI/console files** - Not needed for CLI
- **All enterprise features** - Unnecessary complexity
- **All workflow files** - Overengineered
- **All test files** - Can add your own later
- **SPARC modes** - Buzzword-heavy prompts
- **Swarm strategies** - Overcomplicated
- **Neural network stuff** - Fake/mockups
- **GitHub integration** - Can add later if needed
- **Migration tools** - Not needed
- **Monitoring/analytics** - Unnecessary

### Specific Deletions:
```
# Delete entire directories:
src/ui/
src/enterprise/
src/workflows/
src/templates/
src/migration/
src/automation/
src/agents/
src/neural/
src/verification/
src/tests/
src/cli/simple-commands/sparc-modes/
src/cli/simple-commands/init/templates/
.agents/
docs/
benchmark/
archive/
```

## Files to Modify

### 1. `/src/cli/simple-commands/hive-mind.js`

**Major Changes Needed:**
```javascript
// REMOVE:
- "Queen coordinator" language everywhere
- "COLLECTIVE INTELLIGENCE SYSTEM" headers
- All emoji usage (🧠, 🐝, 👑, etc.)
- Fake MCP tool references (mcp__claude-flow__)
- "greater than sum of parts" claims
- MANDATORY/ABSOLUTE language

// REPLACE WITH:
- "Coordinator" instead of "Queen"
- "Distributed system" instead of "hive mind"
- Plain text status messages
- Correct tool namespace (mcp__ruv-swarm__)
- Humble, verification-focused language
- "should/recommended" instead of "MUST/ALWAYS"
```

**New generateHiveMindPrompt():**
```javascript
function generateCoordinatorPrompt(swarmId, objective, workers, flags) {
  return `Distributed Coordination System
  
Task: ${objective}
System ID: ${swarmId}
Available Workers: ${workers.length}

Instructions:
1. Review the task requirements
2. Check shared memory for existing work
3. Coordinate task distribution if needed
4. Verify all outputs before claiming completion
5. Report both successes AND failures accurately

Available Tools:
- mcp__ruv-swarm__memory_usage: Store/retrieve shared state
- mcp__ruv-swarm__agent_spawn: Create worker records
- mcp__ruv-swarm__task_orchestrate: Coordinate tasks

Guidelines:
- Verify all changes before reporting success
- Ask for confirmation when uncertain
- Focus on practical implementation
- Avoid premature optimization`;
}
```

### 2. `/src/cli/simple-commands/init/index.js`

**Remove:**
- All template copying
- CLAUDE.md generation
- Emoji-heavy success messages

**Keep:**
- Database initialization
- Directory creation
- Basic MCP setup

### 3. `/src/mcp/mcp-server.js`

**Fix tool definitions:**
```javascript
// Change all tool names from generic to namespaced:
'memory_usage' → 'mcp__ruv-swarm__memory_usage'
'agent_spawn' → 'mcp__ruv-swarm__agent_spawn'
```

### 4. `/CLAUDE.md` (Create New)

```markdown
# Project Configuration

## Execution Guidelines

- Verify all operations before claiming success
- Report failures and partial completions honestly
- Use available tools for coordination, not roleplay
- Focus on practical implementation

## Available Tools

Use these MCP tools for coordination:
- mcp__ruv-swarm__memory_usage - Shared state management
- mcp__ruv-swarm__agent_spawn - Worker creation
- mcp__ruv-swarm__task_orchestrate - Task coordination

## Best Practices

1. Check existing work before starting
2. Store progress incrementally
3. Verify outputs match requirements
4. Acknowledge when help is needed
```

## Dependencies to Keep

From `package.json`, keep only:
```json
{
  "dependencies": {
    "@modelcontextprotocol/sdk": "^1.0.4",
    "better-sqlite3": "^11.6.0",
    "chalk": "^5.3.0",
    "ora": "^8.1.1",
    "inquirer": "^9.2.12"
  }
}
```

Remove all others like neural networks, GitHub APIs, etc.

## Implementation Steps

### Phase 1: Clean Fork
1. Fork the repository
2. Delete all unnecessary directories
3. Remove unused imports from remaining files
4. Update package.json with minimal dependencies
5. Run `npm install` to verify

### Phase 2: Fix Prompts
1. Modify `hive-mind.js` to remove problematic language
2. Update prompt generation functions
3. Fix MCP tool namespace references
4. Remove emoji usage throughout

### Phase 3: Simplify Init
1. Strip `init/index.js` to basics
2. Remove template copying
3. Keep only database and directory setup
4. Create simple, sober CLAUDE.md

### Phase 4: Test Core Features
1. Test `claude-flow init` creates database
2. Test `claude-flow hive-mind spawn "task"` works
3. Verify MCP tools are accessible
4. Check memory persistence works

### Phase 5: Documentation
1. Write clear README without buzzwords
2. Document actual capabilities
3. Provide honest examples
4. No claims of "collective intelligence"

## Expected Result

A minimal fork with:
- **~20 core files** (down from 500+)
- **Clean prompts** without roleplay
- **Working MCP server** with correct tools
- **SQLite coordination** for multi-agent work
- **No fake features** or grandiose claims

## Key Files Summary

### Must Keep & Works Well:
- `src/hive-mind/consensus.js` - Excellent implementation!
- `src/memory/sqlite-store.js` - Solid database layer
- `src/db/hive-mind-schema.sql` - Good schema design

### Must Fix:
- `src/cli/simple-commands/hive-mind.js` - Remove Queen complex
- `src/mcp/mcp-server.js` - Fix tool namespaces
- Any file with prompts - Make sober and verification-focused

### Must Delete:
- Everything in `src/agents/` - Roleplay prompts
- Everything in `src/neural/` - Fake implementation
- Everything in `templates/` - Problematic injections

## Testing Checklist

After fork:
- [ ] `npm install` completes
- [ ] `npx claude-flow init` works
- [ ] Creates `.hive-mind/hive.db`
- [ ] `npx claude-flow hive-mind spawn "test"` runs
- [ ] MCP server starts without errors
- [ ] Memory operations work
- [ ] No Queen language in outputs
- [ ] No fake tool errors
- [ ] Claude behaves soberly

This plan gives you a clean, functional fork focused on the core value: SQLite-based coordination with proper MCP tools, without the problematic prompts and unnecessary complexity.