# Claude-Flow Multi-Agent Orchestration System - Architecture PRD

## Executive Summary

Claude-Flow is an enterprise-grade AI agent orchestration platform that enables multiple Claude Code instances to work collaboratively through a sophisticated Model Context Protocol (MCP) server, shared memory system, and event-driven coordination. The system transforms single-agent AI interactions into coordinated multi-agent workflows with persistent memory, inter-agent communication, and automated task orchestration.

### Core Value Proposition
- **Multi-Agent Coordination**: Spawn and coordinate multiple specialized Claude instances
- **Persistent Memory**: SQLite-based shared memory across agents and sessions
- **MCP Integration**: 87+ tools exposed via MCP for agent coordination
- **SPARC Methodology**: Systematic development approach with specialized agent modes
- **Event-Driven Architecture**: Hooks and automation for workflow orchestration

## System Architecture Overview

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    User Interface Layer                       │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │
│  │   CLI    │  │   MCP    │  │  Swarm   │  │Hive-Mind │   │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘   │
└───────────────────────────┬─────────────────────────────────┘
                            │
┌───────────────────────────┴─────────────────────────────────┐
│                    MCP Server Layer                          │
│  ┌────────────────────────────────────────────────────┐    │
│  │  Tool Registry │ Router │ Session Manager │ Auth   │    │
│  └────────────────────────────────────────────────────┘    │
└───────────────────────────┬─────────────────────────────────┘
                            │
┌───────────────────────────┴─────────────────────────────────┐
│                 Agent Orchestration Layer                    │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   Agent      │  │    Task      │  │    Swarm     │     │
│  │   Registry   │  │   Executor   │  │ Coordinator  │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
└───────────────────────────┬─────────────────────────────────┘
                            │
┌───────────────────────────┴─────────────────────────────────┐
│                  Memory & Storage Layer                      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   SQLite     │  │  Distributed │  │   Session    │     │
│  │   Store      │  │    Memory    │  │  Serializer  │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
└──────────────────────────────────────────────────────────────┘
```

### Key Architectural Components

1. **MCP Server** - Protocol implementation for tool exposure
2. **Agent Management** - Lifecycle management for Claude instances
3. **Task Execution** - Orchestration of agent tasks
4. **Memory System** - Persistent shared state
5. **Event System** - Hook-based automation

## Core Components Deep Dive

### 1. MCP Server Implementation

**File**: `src/mcp/server.ts`

The MCP server is the central communication hub that exposes tools to Claude Code instances:

```typescript
export class MCPServer implements IMCPServer {
  private transport: ITransport;
  private toolRegistry: ToolRegistry;
  private router: RequestRouter;
  private sessionManager: ISessionManager;
  private authManager: IAuthManager;
  
  // Key responsibilities:
  // 1. Tool registration and discovery
  // 2. Request routing and handling
  // 3. Session management
  // 4. Authentication and authorization
}
```

**Key Features**:
- Supports stdio, HTTP, and WebSocket transports
- Dynamic tool registration
- Session persistence
- Load balancing support

**Tool Categories**:
- **Agent Management**: spawn, list, terminate, getInfo
- **Task Management**: create, list, status, cancel, assign
- **Memory Management**: query, store, delete, export, import
- **System Monitoring**: status, metrics, health
- **Workflow Tools**: execute, create, list

### 2. Agent Spawning & Management

**Files**: 
- `src/agents/agent-registry.ts` - Agent lifecycle management
- `src/swarm/claude-code-interface.ts` - Claude CLI integration
- `src/swarm/executor.ts` - Task execution engine

#### Agent Spawning Process

1. **Agent Request**: User or system requests agent spawn via MCP tool
2. **Profile Creation**: Agent profile with type, capabilities, system prompt
3. **CLI Invocation**: Spawn Claude Code process via CLI
4. **Process Management**: Track process lifecycle, health, metrics
5. **Registry Update**: Register agent in persistent registry

```javascript
// Example from src/mcp/claude-flow-tools.ts
function createSpawnAgentTool(logger: ILogger): MCPTool {
  return {
    name: 'agents/spawn',
    handler: async (input: any, context?: ClaudeFlowToolContext) => {
      const profile: AgentProfile = {
        id: generateId('agent'),
        name: input.name,
        type: input.type,
        capabilities: input.capabilities || [],
        systemPrompt: input.systemPrompt || getDefaultSystemPrompt(input.type),
      };
      
      const sessionId = await context.orchestrator.spawnAgent(profile);
      return { agentId: profile.id, sessionId, status: 'spawned' };
    }
  };
}
```

#### Agent Types (from `.claude/agents/`)

The system dynamically loads agent type definitions, including:
- `coder` - Code implementation specialist
- `researcher` - Information gathering and analysis
- `architect` - System design and architecture
- `reviewer` - Code review and quality assurance
- `tester` - Test creation and execution
- `coordinator` - Multi-agent orchestration
- And 50+ more specialized types

### 3. Memory System Architecture

**Files**:
- `src/memory/sqlite-store.js` - SQLite persistence layer
- `src/memory/distributed-memory.ts` - Distributed memory coordination
- `src/memory/manager.ts` - Memory management interface

#### SQLite Schema

```sql
CREATE TABLE memory_entries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  key TEXT NOT NULL,
  value TEXT NOT NULL,
  namespace TEXT NOT NULL DEFAULT 'default',
  metadata TEXT,
  created_at INTEGER,
  updated_at INTEGER,
  accessed_at INTEGER,
  access_count INTEGER DEFAULT 0,
  ttl INTEGER,
  expires_at INTEGER,
  UNIQUE(key, namespace)
);
```

#### Memory Location

The system uses `.swarm/memory.db` in the current working directory for persistence:

```javascript
// From src/memory/sqlite-store.js
_getMemoryDirectory() {
  // Always use .swarm directory in current working directory
  return path.join(process.cwd(), '.swarm');
}
```

#### Distributed Memory Features

- **Partitioning**: Logical separation of memory spaces
- **Replication**: Multi-node data replication
- **Consistency**: Configurable consistency levels (eventual, strong)
- **Caching**: In-memory cache with TTL
- **Synchronization**: Cross-agent memory sync

### 4. Inter-Agent Communication

**Files**:
- `src/core/event-bus.ts` - Event-driven communication
- `src/communication/message-bus.ts` - Message passing
- `src/coordination/messaging.ts` - Coordination messages

#### Communication Patterns

1. **Shared Memory**: Agents read/write to shared SQLite database
2. **Event Bus**: Publish-subscribe pattern for notifications
3. **MCP Tools**: Tool-based coordination commands
4. **Process Pipes**: Direct process communication (when needed)

```typescript
// Event-driven coordination example
class SwarmCoordinator {
  private eventBus: IEventBus;
  
  async coordinateTask(task: Task) {
    // Publish task to event bus
    this.eventBus.publish('task:created', { task });
    
    // Agents subscribe to events
    this.eventBus.subscribe('task:created', async (event) => {
      if (this.canHandle(event.task)) {
        await this.claimTask(event.task);
      }
    });
  }
}
```

### 5. Hooks & Automation System

**Files**:
- `src/hooks/index.ts` - Legacy hook system (backward compatibility)
- `src/services/agentic-flow-hooks/` - Modern hook implementation
- `src/verification/hooks.ts` - Verification hooks

#### Hook Types

```javascript
// From src/hooks/index.ts
export const HOOK_TRIGGERS = {
  FILE_SAVE: 'workflow-step',
  FILE_CHANGE: 'workflow-step',
  TASK_COMPLETE: 'workflow-complete',
  AGENT_SPAWN: 'workflow-start',
  WORKFLOW_PHASE: 'workflow-step',
};
```

#### Hook Execution Flow

1. **Event Trigger**: System event occurs (file change, task complete, etc.)
2. **Hook Matching**: Find registered hooks matching the event
3. **Condition Check**: Evaluate hook conditions
4. **Action Execution**: Run hook actions (spawn agent, run command, etc.)
5. **Result Handling**: Process results and trigger follow-up actions

### 6. SPARC Methodology Implementation

**Files**:
- `src/mcp/sparc-modes.ts` - SPARC mode definitions
- `src/swarm/sparc-executor.ts` - SPARC execution engine
- `docs/SPARC.md` - SPARC documentation

#### SPARC Phases

1. **Specification**: Define requirements and constraints
2. **Pseudocode**: Design algorithms and logic
3. **Architecture**: Plan system structure
4. **Refinement**: Iterate and improve
5. **Code**: Implement the solution

#### Mode-Based Agent Specialization

Each SPARC mode provides:
- Specialized system prompts
- Curated tool sets
- Best practices
- Execution patterns

```typescript
// From src/mcp/sparc-modes.ts
export interface SparcMode {
  name: string;
  description: string;
  tools?: string[];
  systemPrompt?: string;
  bestPractices?: string[];
}
```

## Execution Flow & Lifecycle

### 1. System Initialization

```bash
npx claude-flow@alpha init --force
```

1. Creates `.claude/` directory structure
2. Installs MCP server configuration
3. Sets up SQLite database
4. Configures hooks and automation

### 2. Agent Spawning Flow

```bash
claude-flow swarm "Build REST API" --claude
```

1. **Command Parsing**: Parse objective and flags
2. **Strategy Selection**: Determine execution strategy
3. **Agent Determination**: Identify required agent types
4. **Spawn Preparation**: Generate system prompts and configurations
5. **Claude CLI Invocation**: Spawn Claude Code with prepared context
6. **Process Management**: Track and manage spawned processes
7. **Coordination**: Orchestrate multi-agent collaboration

### 3. Task Execution Lifecycle

1. **Task Creation**: Define task with requirements
2. **Agent Assignment**: Match task to capable agent
3. **Execution**: Agent processes task
4. **Memory Updates**: Store results in shared memory
5. **Event Notification**: Publish completion events
6. **Follow-up Actions**: Trigger dependent tasks

### 4. Memory Coordination

1. **Write Operation**: Agent stores data with key/namespace
2. **Replication**: Data replicated to other nodes (if distributed)
3. **Cache Update**: Update in-memory cache
4. **Event Emission**: Notify subscribers of changes
5. **Read Operation**: Other agents query updated data

## Implementation Guide for Migration

### Core Files to Reference

#### MCP Server Setup
- `src/mcp/server.ts` - Main server implementation
- `src/mcp/tools.ts` - Tool registry
- `src/mcp/claude-flow-tools.ts` - Claude-specific tools
- `src/mcp/router.ts` - Request routing

#### Agent Management
- `src/agents/agent-registry.ts` - Agent lifecycle
- `src/agents/agent-manager.ts` - Agent orchestration
- `src/swarm/claude-code-interface.ts` - Claude CLI integration

#### Memory System
- `src/memory/sqlite-store.js` - Persistence layer
- `src/memory/distributed-memory.ts` - Distributed coordination
- `src/memory/manager.ts` - Memory API

#### Execution Engine
- `src/swarm/executor.ts` - Task execution
- `src/coordination/scheduler.ts` - Task scheduling
- `src/task/engine.ts` - Task processing

### Key Design Patterns

1. **Factory Pattern**: Agent and tool creation
2. **Registry Pattern**: Agent and tool registration
3. **Observer Pattern**: Event-driven coordination
4. **Strategy Pattern**: Execution strategies
5. **Repository Pattern**: Memory storage abstraction

### Extension Points

1. **Custom Agent Types**: Add to `.claude/agents/`
2. **Custom Tools**: Register via MCP tool registry
3. **Custom Hooks**: Add to hooks configuration
4. **Custom Memory Stores**: Implement memory store interface
5. **Custom Transports**: Implement transport interface

### Configuration Structure

```javascript
// MCP Configuration (claude_mcp_config.json)
{
  "mcpServers": {
    "claude-flow": {
      "command": "npx",
      "args": ["claude-flow@alpha", "mcp", "start"],
      "env": {}
    }
  }
}
```

### Migration Considerations

1. **Dependencies**:
   - Node.js 20+
   - SQLite3 (via better-sqlite3)
   - MCP SDK (@modelcontextprotocol/sdk)
   - Claude Code CLI

2. **Architecture Decisions**:
   - Event-driven vs polling for coordination
   - SQLite vs other persistence layers
   - Process spawning vs API-based agent creation
   - Centralized vs distributed memory

3. **Security Considerations**:
   - Process isolation
   - Memory access control
   - Tool execution permissions
   - Authentication and authorization

4. **Performance Optimizations**:
   - Connection pooling
   - Memory caching
   - Lazy loading of agents
   - Background task execution

## Best Practices for Implementation

### 1. Agent Design
- Keep agents focused on specific capabilities
- Use clear, descriptive system prompts
- Define explicit tool requirements
- Implement proper error handling

### 2. Memory Management
- Use namespaces for logical separation
- Implement TTL for temporary data
- Clean up expired entries regularly
- Monitor memory usage

### 3. Task Orchestration
- Break complex tasks into subtasks
- Use parallel execution when possible
- Implement retry logic
- Handle failures gracefully

### 4. Communication
- Prefer async communication
- Use events for loose coupling
- Implement timeouts
- Log all communications

### 5. Testing
- Unit test individual components
- Integration test agent interactions
- Load test memory system
- End-to-end test workflows

## Conclusion

Claude-Flow represents a sophisticated approach to multi-agent AI orchestration, combining:
- **MCP protocol** for standardized tool exposure
- **Process management** for Claude instance lifecycle
- **Shared memory** for inter-agent coordination
- **Event-driven architecture** for loose coupling
- **SPARC methodology** for systematic development

The system's modular architecture, clear separation of concerns, and extensive tool ecosystem make it an excellent foundation for building complex multi-agent AI systems. When migrating to other use cases, focus on:

1. Understanding the MCP protocol and tool registration
2. Implementing robust process management
3. Designing appropriate memory schemas
4. Creating specialized agent types
5. Building event-driven coordination

This architecture enables transformation from single-agent interactions to sophisticated multi-agent workflows with persistent context, automated coordination, and systematic development approaches.