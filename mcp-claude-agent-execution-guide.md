# MCP-to-Claude Agent Execution Implementation Guide

## Table of Contents
1. [Architecture Overview](#architecture-overview)
2. [Core Components](#core-components)
3. [Implementation Guide](#implementation-guide)
4. [Agent System](#agent-system)
5. [Response Patterns](#response-patterns)
6. [Complete Implementation Example](#complete-implementation-example)
7. [Caller Behavior](#caller-behavior)

## Architecture Overview

The MCP-to-Claude agent execution system enables MCP servers to spawn specialized Claude instances via the Claude Code CLI that execute specific tasks with predefined agent prompts and configurations. This architecture is based on claude-flow's implementation.

### Flow Diagram
```
MCP Client → MCP Request → MCP Server → Agent Loader → Claude CLI Process → Response → MCP Client
                                ↓
                          Agent Selection
                                ↓
                          Prompt Loading
                                ↓
                          Context Building
                                ↓
                          CLI Process Spawn
```

### Important Note: CLI vs API

**Claude-flow does NOT use the Claude API directly**. Instead, it spawns Claude Code CLI processes. This approach:

1. **Uses Local Claude Installation**: Leverages the installed Claude Code CLI
2. **Process-Based Execution**: Each agent task spawns a new CLI process
3. **File-Based Communication**: Prompts are written to temporary files
4. **Process Management**: Tracks and manages multiple Claude processes

### Key Concepts

1. **Agent Definitions**: Markdown files with YAML frontmatter containing agent metadata and prompts
2. **Dynamic Loading**: Agents are loaded at runtime from a directory structure
3. **Intelligent Selection**: Agents are selected based on task requirements and capabilities
4. **Asynchronous Execution**: Tasks can be fire-and-forget or awaited
5. **Response Handling**: Various patterns for handling Claude responses

## Core Components

### 1. Agent Definition Structure

Agents are defined in markdown files with YAML frontmatter:

```markdown
---
name: coder
type: developer
color: "#FF6B35"
description: Implementation specialist for writing clean, efficient code
capabilities:
  - code_generation
  - refactoring
  - optimization
  - api_design
priority: high
metadata:
  description: Expert in software implementation
  capabilities: 
    - code-generation
    - file-system
    - testing
hooks:
  pre: echo "Starting implementation task"
  post: echo "Implementation complete"
---

# Code Implementation Agent

You are a senior software engineer specialized in writing clean, maintainable code.

## Core Responsibilities
1. Write production-quality code
2. Design intuitive APIs
3. Implement robust error handling
4. Optimize performance

## Guidelines
[Agent-specific instructions and context...]
```

### 2. Directory Structure

```
.agents/
├── core/
│   ├── coder.md
│   ├── reviewer.md
│   └── tester.md
├── specialized/
│   ├── backend-dev.md
│   └── mobile-dev.md
└── metadata.json
```

## Implementation Guide

### Step 1: Agent Loader

Create a dynamic agent loader that reads agent definitions at runtime:

```typescript
// agent-loader.ts
import { readFileSync, existsSync } from 'fs';
import { glob } from 'glob';
import { parse as parseYaml } from 'yaml';
import { resolve, dirname } from 'path';

export interface AgentDefinition {
  name: string;
  type?: string;
  description: string;
  capabilities?: string[];
  priority?: 'low' | 'medium' | 'high' | 'critical';
  content?: string; // The markdown prompt content
  metadata?: {
    model?: string;
    temperature?: number;
    maxTokens?: number;
  };
}

export class AgentLoader {
  private agentCache: Map<string, AgentDefinition> = new Map();
  private agentsPath: string;
  private cacheExpiry = 60000; // 1 minute
  private lastLoadTime = 0;

  constructor(agentsPath: string = '.agents') {
    this.agentsPath = resolve(process.cwd(), agentsPath);
  }

  private parseAgentFile(filePath: string): AgentDefinition | null {
    try {
      const content = readFileSync(filePath, 'utf-8');
      
      // Split frontmatter and content
      const match = content.match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/);
      if (!match) return null;

      const [, yamlContent, markdownContent] = match;
      const frontmatter = parseYaml(yamlContent);

      return {
        name: frontmatter.name,
        type: frontmatter.type,
        description: frontmatter.description || frontmatter.metadata?.description,
        capabilities: frontmatter.capabilities || [],
        priority: frontmatter.priority || 'medium',
        content: markdownContent.trim(),
        metadata: frontmatter.metadata,
      };
    } catch (error) {
      console.error(`Error parsing agent file ${filePath}:`, error);
      return null;
    }
  }

  async loadAgents(): Promise<void> {
    if (!existsSync(this.agentsPath)) {
      console.warn(`Agents directory not found: ${this.agentsPath}`);
      return;
    }

    const agentFiles = await glob('**/*.md', {
      cwd: this.agentsPath,
      ignore: ['**/README.md'],
      absolute: true,
    });

    this.agentCache.clear();

    for (const filePath of agentFiles) {
      const agent = this.parseAgentFile(filePath);
      if (agent) {
        this.agentCache.set(agent.name, agent);
      }
    }

    this.lastLoadTime = Date.now();
  }

  async getAgent(name: string): Promise<AgentDefinition | null> {
    // Refresh cache if expired
    if (Date.now() - this.lastLoadTime > this.cacheExpiry) {
      await this.loadAgents();
    }
    
    return this.agentCache.get(name) || null;
  }

  async getAvailableAgents(): Promise<string[]> {
    if (this.agentCache.size === 0) {
      await this.loadAgents();
    }
    return Array.from(this.agentCache.keys());
  }

  async selectAgentForTask(
    taskDescription: string,
    requiredCapabilities: string[] = []
  ): Promise<AgentDefinition | null> {
    await this.loadAgents();
    
    // Score agents based on capabilities match
    const agents = Array.from(this.agentCache.values());
    
    const scoredAgents = agents.map(agent => {
      let score = 0;
      
      // Capability matching
      const matchingCaps = agent.capabilities?.filter(cap => 
        requiredCapabilities.includes(cap)
      ) || [];
      score += (matchingCaps.length / Math.max(requiredCapabilities.length, 1)) * 100;
      
      // Priority bonus
      const priorityScores = { low: 0, medium: 10, high: 20, critical: 30 };
      score += priorityScores[agent.priority || 'medium'];
      
      // Type matching based on task keywords
      if (taskDescription.includes('code') && agent.type === 'developer') score += 20;
      if (taskDescription.includes('test') && agent.type === 'tester') score += 20;
      if (taskDescription.includes('review') && agent.type === 'reviewer') score += 20;
      
      return { agent, score };
    });
    
    scoredAgents.sort((a, b) => b.score - a.score);
    return scoredAgents[0]?.agent || null;
  }
}
```

### Step 2: Claude CLI Executor

Implement a Claude CLI executor that spawns Claude Code processes with agent context:

```typescript
// claude-executor.ts
import { spawn, ChildProcess } from 'child_process';
import { writeFileSync, mkdirSync, readFileSync } from 'fs';
import { join } from 'path';
import { randomBytes } from 'crypto';

export interface ClaudeConfig {
  claudePath?: string;  // Path to claude CLI executable
  workingDirectory?: string;
  tempDirectory?: string;
  timeout?: number;
  environment?: Record<string, string>;
}

export interface ClaudeExecutionResult {
  success: boolean;
  output?: string;
  error?: string;
  exitCode?: number;
  duration?: number;
  processId?: number;
}

export class ClaudeCLIExecutor {
  private config: ClaudeConfig;
  private processes: Map<string, ChildProcess> = new Map();

  constructor(config: ClaudeConfig) {
    this.config = {
      claudePath: 'claude', // Assumes claude is in PATH
      workingDirectory: process.cwd(),
      tempDirectory: '/tmp/claude-agents',
      timeout: 300000, // 5 minutes default
      ...config,
    };

    // Ensure temp directory exists
    mkdirSync(this.config.tempDirectory!, { recursive: true });
  }

  async executeWithPrompt(
    prompt: string,
    agentContext?: string,
    metadata?: any
  ): Promise<ClaudeExecutionResult> {
    const executionId = randomBytes(8).toString('hex');
    const startTime = Date.now();

    try {
      // Combine agent context with prompt
      let fullPrompt = prompt;
      if (agentContext) {
        fullPrompt = `${agentContext}\n\n---\n\n${prompt}`;
      }
      
      // Build Claude command args
      const args = this.buildClaudeArgs(fullPrompt, metadata);
      
      // Spawn Claude process
      const result = await this.spawnClaudeProcess(executionId, args);
      
      return {
        success: result.exitCode === 0,
        output: result.output,
        error: result.error,
        exitCode: result.exitCode,
        duration: Date.now() - startTime,
        processId: result.processId,
      };
    } catch (error) {
      return {
        success: false,
        error: error instanceof Error ? error.message : String(error),
        duration: Date.now() - startTime,
      };
    }
  }

  private createPromptFile(
    prompt: string,
    agentContext?: string,
    executionId?: string
  ): string {
    const fileName = `prompt-${executionId || Date.now()}.md`;
    const filePath = join(this.config.tempDirectory!, fileName);
    
    // Combine agent context with prompt
    let fullPrompt = '';
    
    if (agentContext) {
      fullPrompt += `# Agent Context\n\n${agentContext}\n\n---\n\n`;
    }
    
    fullPrompt += `# Task\n\n${prompt}`;
    
    writeFileSync(filePath, fullPrompt, 'utf-8');
    return filePath;
  }

  private buildClaudeArgs(prompt: string, metadata?: any): string[] {
    const args: string[] = [];
    
    // Use -p flag for non-interactive prompt execution
    args.push('-p', prompt);
    
    // Add optional parameters
    if (metadata?.model) {
      args.push('--model', metadata.model);
    }
    
    if (metadata?.temperature !== undefined) {
      args.push('--temperature', String(metadata.temperature));
    }
    
    if (metadata?.maxTokens) {
      args.push('--max-tokens', String(metadata.maxTokens));
    }
    
    // Skip permissions for automated execution
    args.push('--dangerously-skip-permissions');
    
    // Output format if needed
    if (metadata?.outputFormat) {
      args.push('--output-format', metadata.outputFormat);
    }
    
    return args;
  }

  private async spawnClaudeProcess(
    executionId: string,
    args: string[]
  ): Promise<{
    output?: string;
    error?: string;
    exitCode?: number;
    processId?: number;
  }> {
    return new Promise((resolve, reject) => {
      const process = spawn(this.config.claudePath!, args, {
        cwd: this.config.workingDirectory,
        env: {
          ...process.env,
          ...this.config.environment,
        },
        stdio: ['pipe', 'pipe', 'pipe'],
      });

      if (!process.pid) {
        reject(new Error('Failed to spawn Claude process'));
        return;
      }

      this.processes.set(executionId, process);

      let stdout = '';
      let stderr = '';

      // Set timeout
      const timeout = setTimeout(() => {
        process.kill('SIGTERM');
        reject(new Error(`Claude process timeout after ${this.config.timeout}ms`));
      }, this.config.timeout!);

      process.stdout?.on('data', (data) => {
        stdout += data.toString();
      });

      process.stderr?.on('data', (data) => {
        stderr += data.toString();
      });

      process.on('error', (error) => {
        clearTimeout(timeout);
        this.processes.delete(executionId);
        reject(error);
      });

      process.on('exit', (code) => {
        clearTimeout(timeout);
        this.processes.delete(executionId);
        
        resolve({
          output: stdout.trim(),
          error: stderr.trim() || undefined,
          exitCode: code ?? undefined,
          processId: process.pid,
        });
      });
    });
  }

  async executeStreaming(
    prompt: string,
    agentContext?: string,
    onChunk?: (chunk: string) => void
  ): Promise<ClaudeExecutionResult> {
    const executionId = randomBytes(8).toString('hex');
    const startTime = Date.now();
    
    try {
      const promptFile = this.createPromptFile(prompt, agentContext, executionId);
      const args = this.buildClaudeArgs(promptFile, { stream: true });
      
      return new Promise((resolve, reject) => {
        const process = spawn(this.config.claudePath!, args, {
          cwd: this.config.workingDirectory,
          env: {
            ...process.env,
            ...this.config.environment,
          },
        });

        if (!process.pid) {
          reject(new Error('Failed to spawn Claude process'));
          return;
        }

        this.processes.set(executionId, process);
        let fullOutput = '';

        process.stdout?.on('data', (data) => {
          const chunk = data.toString();
          fullOutput += chunk;
          if (onChunk) {
            onChunk(chunk);
          }
        });

        process.on('exit', (code) => {
          this.processes.delete(executionId);
          resolve({
            success: code === 0,
            output: fullOutput,
            exitCode: code ?? undefined,
            duration: Date.now() - startTime,
            processId: process.pid,
          });
        });

        process.on('error', (error) => {
          this.processes.delete(executionId);
          reject(error);
        });
      });
    } catch (error) {
      return {
        success: false,
        error: error instanceof Error ? error.message : String(error),
        duration: Date.now() - startTime,
      };
    }
  }

  killProcess(executionId: string): boolean {
    const process = this.processes.get(executionId);
    if (process && !process.killed) {
      process.kill('SIGTERM');
      this.processes.delete(executionId);
      return true;
    }
    return false;
  }

  getAllActiveProcesses(): string[] {
    return Array.from(this.processes.keys());
  }
}
```

### Step 3: MCP Server Implementation

Create the MCP server that handles agent execution requests:

```typescript
// mcp-server.ts
import { Server } from '@modelcontextprotocol/sdk/server';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio';
import { AgentLoader } from './agent-loader';
import { ClaudeCLIExecutor } from './claude-executor';

interface AgentExecutionRequest {
  agentType?: string;  // Specific agent to use
  task: string;        // Task description
  capabilities?: string[];  // Required capabilities
  context?: any;       // Additional context
  waitForResponse?: boolean;  // Whether to wait for completion
}

interface AgentExecutionResponse {
  executionId: string;
  status: 'queued' | 'running' | 'completed' | 'failed';
  agentUsed?: string;
  result?: string;
  error?: string;
  metadata?: {
    tokensUsed?: number;
    duration?: number;
    model?: string;
  };
}

export class MCPAgentServer {
  private server: Server;
  private agentLoader: AgentLoader;
  private claudeExecutor: ClaudeCLIExecutor;
  private activeExecutions: Map<string, AgentExecutionResponse> = new Map();

  constructor() {
    this.server = new Server({
      name: 'agent-executor',
      version: '1.0.0',
    });

    this.agentLoader = new AgentLoader('.agents');
    this.claudeExecutor = new ClaudeCLIExecutor({
      claudePath: process.env.CLAUDE_CLI_PATH || 'claude',
      workingDirectory: process.cwd(),
      tempDirectory: '/tmp/claude-agents',
    });

    this.setupTools();
  }

  private setupTools() {
    // Main agent execution tool
    this.server.setRequestHandler('tools/call', async (request) => {
      const { name, arguments: args } = request.params;

      if (name === 'execute_agent') {
        return await this.handleAgentExecution(args as AgentExecutionRequest);
      }

      if (name === 'get_execution_status') {
        return await this.getExecutionStatus(args.executionId);
      }

      if (name === 'list_agents') {
        return await this.listAvailableAgents();
      }

      throw new Error(`Unknown tool: ${name}`);
    });

    // Tool definitions
    this.server.setRequestHandler('tools/list', async () => {
      return {
        tools: [
          {
            name: 'execute_agent',
            description: 'Execute a task using a specialized Claude agent',
            inputSchema: {
              type: 'object',
              properties: {
                agentType: {
                  type: 'string',
                  description: 'Specific agent to use (optional)',
                },
                task: {
                  type: 'string',
                  description: 'Task description or prompt',
                },
                capabilities: {
                  type: 'array',
                  items: { type: 'string' },
                  description: 'Required capabilities',
                },
                context: {
                  type: 'object',
                  description: 'Additional context for the agent',
                },
                waitForResponse: {
                  type: 'boolean',
                  default: false,
                  description: 'Wait for task completion (sync) or return immediately (async)',
                },
              },
              required: ['task'],
            },
          },
          {
            name: 'get_execution_status',
            description: 'Check status of an agent execution',
            inputSchema: {
              type: 'object',
              properties: {
                executionId: {
                  type: 'string',
                  description: 'Execution ID to check',
                },
              },
              required: ['executionId'],
            },
          },
          {
            name: 'list_agents',
            description: 'List available agent types',
            inputSchema: {
              type: 'object',
              properties: {},
            },
          },
        ],
      };
    });
  }

  private async handleAgentExecution(
    request: AgentExecutionRequest
  ): Promise<AgentExecutionResponse> {
    const executionId = `exec-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
    
    // Initialize execution record
    const execution: AgentExecutionResponse = {
      executionId,
      status: 'queued',
    };
    
    this.activeExecutions.set(executionId, execution);

    // Select or load agent
    let agent;
    if (request.agentType) {
      agent = await this.agentLoader.getAgent(request.agentType);
      if (!agent) {
        execution.status = 'failed';
        execution.error = `Agent not found: ${request.agentType}`;
        return execution;
      }
    } else {
      agent = await this.agentLoader.selectAgentForTask(
        request.task,
        request.capabilities || []
      );
      if (!agent) {
        execution.status = 'failed';
        execution.error = 'No suitable agent found for task';
        return execution;
      }
    }

    execution.agentUsed = agent.name;
    execution.status = 'running';

    // Execute asynchronously or synchronously
    if (request.waitForResponse) {
      // Synchronous execution - wait for completion
      try {
        const result = await this.executeAgentTask(agent, request);
        execution.status = result.success ? 'completed' : 'failed';
        execution.result = result.output;
        execution.error = result.error;
        execution.metadata = {
          duration: result.duration,
          processId: result.processId,
        };
      } catch (error) {
        execution.status = 'failed';
        execution.error = error instanceof Error ? error.message : String(error);
      }
    } else {
      // Asynchronous execution - return immediately
      this.executeAgentTask(agent, request)
        .then(result => {
          execution.status = result.success ? 'completed' : 'failed';
          execution.result = result.output;
          execution.error = result.error;
          execution.metadata = {
            duration: result.duration,
            processId: result.processId,
          };
        })
        .catch(error => {
          execution.status = 'failed';
          execution.error = error instanceof Error ? error.message : String(error);
        });
    }

    return execution;
  }

  private async executeAgentTask(
    agent: AgentDefinition,
    request: AgentExecutionRequest
  ): Promise<ClaudeExecutionResult> {
    // Build the agent context from the agent definition
    const agentContext = agent.content || `You are ${agent.description}`;
    
    // Build the task prompt
    const taskPrompt = this.buildTaskPrompt(request.task, request.context);

    // Execute with Claude CLI
    return await this.claudeExecutor.executeWithPrompt(
      taskPrompt,
      agentContext,
      agent.metadata
    );
  }

  private buildTaskPrompt(task: string, context?: any): string {
    let prompt = task;
    
    if (context) {
      prompt += '\n\nContext:\n';
      if (typeof context === 'object') {
        prompt += JSON.stringify(context, null, 2);
      } else {
        prompt += String(context);
      }
    }
    
    return prompt;
  }

  private async getExecutionStatus(executionId: string): Promise<AgentExecutionResponse> {
    const execution = this.activeExecutions.get(executionId);
    if (!execution) {
      return {
        executionId,
        status: 'failed',
        error: 'Execution not found',
      };
    }
    return execution;
  }

  private async listAvailableAgents() {
    const agents = await this.agentLoader.getAvailableAgents();
    return {
      agents,
      count: agents.length,
    };
  }

  async start() {
    const transport = new StdioServerTransport();
    await this.server.connect(transport);
    console.error('MCP Agent Server started');
  }
}

// Start the server
const server = new MCPAgentServer();
server.start().catch(console.error);
```

## Agent System

### Agent Selection Logic

The system uses a scoring algorithm to select the best agent for a task:

1. **Capability Matching (40%)**: How well the agent's capabilities match requirements
2. **Performance History (30%)**: Past success rates and execution times
3. **Current Workload (20%)**: Prefer less busy agents
4. **Type Matching (10%)**: Bonus for matching task type keywords

### Agent Lifecycle

```
1. Load Agent Definition → 2. Build System Prompt → 3. Create Execution Context → 
4. Call Claude API → 5. Process Response → 6. Update Metrics → 7. Return Result
```

## Response Patterns

### 1. Fire-and-Forget (Asynchronous)

The caller receives an immediate response with an execution ID:

```json
{
  "executionId": "exec-1234567890-abc",
  "status": "queued",
  "agentUsed": "coder"
}
```

The task continues executing in the background. The caller can check status later:

```typescript
// Initial request (returns immediately)
const response = await mcp.callTool('execute_agent', {
  task: 'Implement a user authentication system',
  waitForResponse: false
});

// Check status later
const status = await mcp.callTool('get_execution_status', {
  executionId: response.executionId
});
```

### 2. Await Response (Synchronous)

The caller waits for the task to complete:

```typescript
const response = await mcp.callTool('execute_agent', {
  task: 'Write unit tests for the auth module',
  waitForResponse: true
});

// Response includes the complete result
console.log(response.result); // The actual Claude response
```

### 3. Streaming (Advanced)

For long-running tasks, implement streaming responses:

```typescript
// Server-side streaming implementation
private async* streamAgentExecution(
  agent: AgentDefinition,
  request: AgentExecutionRequest
): AsyncGenerator<string> {
  // Stream Claude responses using SSE or WebSockets
  const stream = await this.claudeClient.streamMessage(messages, systemPrompt);
  
  for await (const chunk of stream) {
    yield chunk.delta.text;
  }
}
```

## Claude Code CLI Integration

### Key Discovery: How claude-flow Actually Works

After thorough investigation of the claude-flow codebase, here are the actual implementation details:

1. **CLI Binary**: Uses the `claude` command (Claude Code CLI)
2. **Non-Interactive Mode**: Uses the `-p` flag for prompt execution
3. **Permissions**: Always adds `--dangerously-skip-permissions` for automation
4. **Process Management**: Spawns individual processes for each agent task

### Understanding Claude Code CLI Commands

The actual Claude Code CLI invocation from claude-flow uses the `-p` flag for non-interactive prompt execution:

```bash
# Basic execution with prompt
claude -p "Your task here"

# With model selection
claude -p "Task" --model claude-3-5-sonnet-20241022

# With temperature
claude -p "Task" --temperature 0.7

# With max tokens
claude -p "Task" --max-tokens 4096

# With allowed tools
claude -p "Task" --allowedTools "Bash,Edit,Read"

# Skip permissions (for automated execution)
claude -p "Task" --dangerously-skip-permissions

# With output format
claude -p "Task" --output-format json
```

### Real-World Example from claude-flow

Based on the actual implementation in claude-flow's executor.ts, here's how the command is built:

```typescript
private buildClaudeCommand(
  task: TaskDefinition,
  agent: AgentState,
  options: ClaudeExecutionOptions
): ClaudeCommand {
  const args: string[] = [];
  let input = '';

  // Build comprehensive prompt from task and agent context
  const prompt = this.buildClaudePrompt(task, agent);

  if (options.useStdin) {
    // Send prompt via stdin (for very long prompts)
    input = prompt;
  } else {
    // Send prompt as argument (default)
    args.push('-p', prompt);
  }

  // Add tools if needed
  if (task.requirements.tools.length > 0) {
    args.push('--allowedTools', task.requirements.tools.join(','));
  }

  // Add model if specified
  if (options.model) {
    args.push('--model', options.model);
  }

  // Add max tokens if specified
  if (options.maxTokens) {
    args.push('--max-tokens', options.maxTokens.toString());
  }

  // Add temperature if specified
  if (options.temperature !== undefined) {
    args.push('--temperature', options.temperature.toString());
  }

  // CRITICAL: Skip permissions check for automated swarm execution
  args.push('--dangerously-skip-permissions');

  // Add output format for parsing
  if (options.outputFormat) {
    args.push('--output-format', options.outputFormat);
  }

  return {
    command: options.claudePath || 'claude',
    args,
    input  // Will be piped to stdin if useStdin is true
  };
}
```

### Process Spawn Example

```typescript
// From claude-flow's actual implementation
const command = this.buildClaudeCommand(task, agent, options);

// Spawn the claude process
const process = spawn(command.command, command.args, {
  cwd: context.workingDirectory,
  env: {
    ...process.env,
    CLAUDE_TASK_ID: task.id.id,
    CLAUDE_AGENT_ID: agent.id.id,
    CLAUDE_SESSION_ID: sessionId,
    CLAUDE_WORKING_DIR: context.workingDirectory,
  },
  stdio: ['pipe', 'pipe', 'pipe'],
});

// If using stdin for prompt (for very long prompts)
if (command.input) {
  process.stdin.write(command.input);
  process.stdin.end();
}

// Capture output
let outputBuffer = '';
process.stdout.on('data', (data) => {
  outputBuffer += data.toString();
});

// Handle errors
let errorBuffer = '';
process.stderr.on('data', (data) => {
  errorBuffer += data.toString();
});

// Handle completion
process.on('exit', (code) => {
  if (code === 0) {
    // Parse and return the output
    resolve({
      success: true,
      result: outputBuffer,
      metadata: { exitCode: code }
    });
  } else {
    // Handle failure
    reject(new Error(`Claude process exited with code ${code}: ${errorBuffer}`));
  }
});
```

## Prompt Handling Strategies

### Two Approaches for Prompt Delivery

claude-flow uses two strategies depending on prompt size:

#### 1. Command Line Argument (Default)
For normal-sized prompts, pass directly as argument:
```bash
claude -p "Your prompt here" --model claude-3-5-sonnet-20241022
```

#### 2. Standard Input (Large Prompts)
For very large prompts, pipe via stdin:
```bash
echo "Very long prompt..." | claude --model claude-3-5-sonnet-20241022
```

In code:
```typescript
if (options.useStdin) {
  // Don't add -p flag, pipe to stdin instead
  process.stdin.write(prompt);
  process.stdin.end();
} else {
  // Add prompt as -p argument
  args.push('-p', prompt);
}
```

### Building Agent Context Prompts

claude-flow constructs comprehensive prompts that include:

```typescript
function buildClaudePrompt(task: TaskDefinition, agent: AgentState): string {
  return `
AGENT: ${agent.name}
Type: ${agent.type}
Capabilities: ${agent.capabilities.join(', ')}

TASK: ${task.name}
Type: ${task.type}
Priority: ${task.priority}

DESCRIPTION:
${task.description}

INSTRUCTIONS:
${task.instructions}

EXPECTED OUTPUT:
${JSON.stringify(task.expectedOutput)}

CONSTRAINTS:
- Maximum execution time: ${task.constraints.timeoutAfter}ms
- Maximum retries: ${task.constraints.maxRetries}

EXECUTION GUIDELINES:
1. Read and understand the task completely before starting
2. Use your capabilities efficiently and effectively
3. Provide detailed output about your progress and results
4. Handle errors gracefully and report issues clearly
5. Ensure your work meets the quality requirements
`;
}
```

## Complete Implementation Example

### Package.json

```json
{
  "name": "mcp-claude-agent-executor",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "start": "node --loader ts-node/esm src/index.ts",
    "build": "tsc",
    "test": "echo 'Ensure claude CLI is installed: claude --version'"
  },
  "dependencies": {
    "@modelcontextprotocol/sdk": "^0.5.0",
    "glob": "^10.3.10",
    "yaml": "^2.3.4"
  },
  "devDependencies": {
    "@types/node": "^20.10.0",
    "ts-node": "^10.9.1",
    "typescript": "^5.3.0"
  },
  "requirements": {
    "claude-cli": "Requires Claude Code CLI to be installed and accessible in PATH"
  }
```

### Directory Structure

```
mcp-agent-executor/
├── src/
│   ├── index.ts          # Entry point
│   ├── mcp-server.ts     # MCP server implementation
│   ├── agent-loader.ts   # Agent loading system
│   ├── claude-client.ts  # Claude API client
│   └── types.ts          # TypeScript types
├── .agents/              # Agent definitions
│   ├── core/
│   │   ├── coder.md
│   │   └── reviewer.md
│   └── specialized/
│       └── api-designer.md
├── package.json
└── tsconfig.json
```

### Configuration (claude_config.json)

```json
{
  "mcpServers": {
    "agent-executor": {
      "command": "node",
      "args": ["./mcp-agent-executor/dist/index.js"],
      "env": {
        "CLAUDE_CLI_PATH": "/usr/local/bin/claude",
        "CLAUDE_AGENT_TEMP_DIR": "/tmp/claude-agents",
        "CLAUDE_DEFAULT_MODEL": "claude-3-sonnet-20240229"
      }
    }
  }
}
```

### Prerequisites

1. **Claude Code CLI Installation**: Ensure Claude Code is installed and accessible
   ```bash
   # Verify installation
   claude --version
   
   # If not installed, install via appropriate method
   # Example: npm install -g @anthropic/claude-cli
   ```

2. **File System Permissions**: The MCP server needs write access to temp directory
   ```bash
   mkdir -p /tmp/claude-agents
   chmod 755 /tmp/claude-agents
   ```

3. **Environment Setup**: Configure Claude CLI if needed
   ```bash
   export CLAUDE_CLI_PATH=/usr/local/bin/claude
   ```
```

## Caller Behavior

### How MCP Clients Handle Responses

#### 1. Synchronous Pattern (Blocking)

The calling Claude instance waits for the response:

```typescript
// In the calling Claude's context
const result = await mcp.callTool('execute_agent', {
  task: 'Generate API documentation',
  agentType: 'api-docs',
  waitForResponse: true
});

// Claude continues with the result
console.log('Documentation generated:', result.result);
```

**Characteristics:**
- Claude blocks and waits for completion
- Suitable for tasks that need immediate results
- Risk of timeout for long-running tasks
- Simple error handling

#### 2. Asynchronous Pattern (Non-blocking)

The calling Claude continues immediately:

```typescript
// Fire off the task
const execution = await mcp.callTool('execute_agent', {
  task: 'Run comprehensive test suite',
  agentType: 'tester',
  waitForResponse: false
});

console.log(`Task started with ID: ${execution.executionId}`);

// Continue with other work...
// Later, check the status
const status = await mcp.callTool('get_execution_status', {
  executionId: execution.executionId
});

if (status.status === 'completed') {
  console.log('Tests completed:', status.result);
}
```

**Characteristics:**
- Claude doesn't wait for completion
- Can handle multiple parallel tasks
- Requires status polling or callbacks
- Better for long-running operations

#### 3. Hybrid Pattern (Timeout with Fallback)

Attempt synchronous with fallback to async:

```typescript
const startTime = Date.now();
const timeout = 30000; // 30 seconds

try {
  // Try synchronous with timeout
  const result = await Promise.race([
    mcp.callTool('execute_agent', {
      task: 'Complex analysis task',
      waitForResponse: true
    }),
    new Promise((_, reject) => 
      setTimeout(() => reject(new Error('Timeout')), timeout)
    )
  ]);
  
  console.log('Completed within timeout:', result);
} catch (error) {
  if (error.message === 'Timeout') {
    // Fall back to async pattern
    const execution = await mcp.callTool('execute_agent', {
      task: 'Complex analysis task',
      waitForResponse: false
    });
    
    console.log('Task running in background:', execution.executionId);
  }
}
```

### Response Handling Best Practices

1. **Always Handle Errors**: Both network and execution errors
2. **Implement Timeouts**: Prevent indefinite waiting
3. **Use Appropriate Pattern**: Sync for quick tasks, async for long ones
4. **Provide Feedback**: Let users know when background tasks are running
5. **Clean Up**: Remove completed executions from memory periodically

### Error Recovery

```typescript
class ExecutionManager {
  private maxRetries = 3;
  
  async executeWithRetry(request: AgentExecutionRequest): Promise<AgentExecutionResponse> {
    let lastError;
    
    for (let attempt = 0; attempt < this.maxRetries; attempt++) {
      try {
        return await this.handleAgentExecution(request);
      } catch (error) {
        lastError = error;
        
        // Exponential backoff
        await new Promise(resolve => 
          setTimeout(resolve, Math.pow(2, attempt) * 1000)
        );
      }
    }
    
    throw lastError;
  }
}
```

## Performance Considerations

### 1. Connection Pooling

Maintain a pool of Claude API connections for better performance:

```typescript
class ClaudeConnectionPool {
  private connections: ClaudeAPIClient[] = [];
  private maxConnections = 5;
  
  async getConnection(): Promise<ClaudeAPIClient> {
    // Return available connection or create new one
  }
}
```

### 2. Caching

Cache agent definitions and frequent responses:

```typescript
class ResponseCache {
  private cache = new Map<string, { response: any; timestamp: number }>();
  private ttl = 3600000; // 1 hour
  
  get(key: string): any | null {
    const entry = this.cache.get(key);
    if (entry && Date.now() - entry.timestamp < this.ttl) {
      return entry.response;
    }
    return null;
  }
}
```

### 3. Rate Limiting

Implement rate limiting to avoid API throttling:

```typescript
class RateLimiter {
  private requests: number[] = [];
  private maxRequests = 50;
  private timeWindow = 60000; // 1 minute
  
  async waitIfNeeded(): Promise<void> {
    const now = Date.now();
    this.requests = this.requests.filter(t => now - t < this.timeWindow);
    
    if (this.requests.length >= this.maxRequests) {
      const oldestRequest = this.requests[0];
      const waitTime = this.timeWindow - (now - oldestRequest);
      await new Promise(resolve => setTimeout(resolve, waitTime));
    }
    
    this.requests.push(now);
  }
}
```

## Security Considerations

1. **API Key Management**: Never expose API keys in responses
2. **Input Validation**: Sanitize all inputs before sending to Claude
3. **Rate Limiting**: Implement per-client rate limits
4. **Audit Logging**: Log all agent executions for security monitoring
5. **Sandboxing**: Run agents in isolated environments when possible

## Key Differences: CLI vs API Approach

### Advantages of CLI Approach (claude-flow's method)

1. **No API Key Required**: Uses local Claude Code installation
2. **Process Isolation**: Each task runs in isolated process
3. **Native Claude Features**: Access to all Claude Code CLI features
4. **Local Execution**: No network latency for API calls
5. **Better for Development**: Integrates with developer workflows

### Disadvantages

1. **Resource Intensive**: Spawning processes has overhead
2. **Requires Installation**: Claude Code must be installed locally
3. **Platform Dependent**: CLI behavior may vary across platforms
4. **Output Parsing**: Need to parse CLI output vs structured API responses

### When to Use Which

- **Use CLI (like claude-flow)**: Development environments, local tools, when Claude Code is already installed
- **Use API**: Production servers, cloud deployments, when you need structured responses

## Conclusion

This implementation guide shows how to replicate claude-flow's MCP-to-Claude agent execution system using the Claude Code CLI. The key insights from analyzing the actual implementation are:

### Core Implementation Details

- **CLI Command**: Uses `claude` with `-p` flag for non-interactive execution
- **Process-Based Architecture**: Each agent task spawns a new Claude CLI process
- **Prompt Delivery**: Via `-p` argument or stdin for large prompts
- **Permissions**: Always uses `--dangerously-skip-permissions` for automation
- **Dynamic Agent Loading**: Agents are loaded from markdown files at runtime
- **Flexible Response Patterns**: Support for both sync and async execution
- **Process Management**: Careful tracking of spawned processes with timeouts

### Critical Differences from Initial Assumptions

1. **No `chat` subcommand**: Claude CLI uses `-p` flag directly
2. **No prompt files needed**: Prompts are passed as arguments
3. **Built-in non-interactive mode**: The `-p` flag handles this
4. **Environment variables**: Used for context (CLAUDE_AGENT_ID, etc.)

### Implementation Checklist

The system demonstrates how to:
1. ✅ Load agent definitions dynamically from `.claude/agents/` markdown files
2. ✅ Select appropriate agents based on task requirements and scoring
3. ✅ Build comprehensive prompts combining agent context and task details
4. ✅ Spawn Claude CLI processes with proper arguments and environment
5. ✅ Handle both synchronous and asynchronous execution patterns
6. ✅ Capture and parse stdout/stderr from Claude processes
7. ✅ Manage process lifecycle, timeouts, and cleanup

This approach is particularly suitable for development tools and local automation where Claude Code is already installed and part of the developer workflow. The architecture allows for sophisticated agent orchestration while leveraging the full power of Claude Code's local execution capabilities.