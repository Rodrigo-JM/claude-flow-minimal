import { promises as fs } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import Database from 'better-sqlite3';
import chalk from 'chalk';
import ora from 'ora';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

export async function initCommand(options = {}) {
  const spinner = ora('Initializing claude-flow...').start();
  const workingDir = process.cwd();
  
  try {
    // Create directories
    const dirs = [
      '.claude',
      '.claude/memory',
      '.hive-mind',
      '.hive-mind/sessions'
    ];
    
    for (const dir of dirs) {
      await fs.mkdir(join(workingDir, dir), { recursive: true });
    }
    
    // Initialize SQLite database
    const dbPath = join(workingDir, '.hive-mind/hive.db');
    const db = new Database(dbPath);
    
    // Create schema
    const schemaPath = join(__dirname, '../../../db/hive-mind-schema.sql');
    let schema;
    try {
      schema = await fs.readFile(schemaPath, 'utf8');
    } catch (error) {
      // If schema file doesn't exist, use basic schema
      schema = `
        CREATE TABLE IF NOT EXISTS sessions (
          id TEXT PRIMARY KEY,
          name TEXT,
          objective TEXT,
          status TEXT,
          created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
        
        CREATE TABLE IF NOT EXISTS workers (
          id TEXT PRIMARY KEY,
          session_id TEXT,
          type TEXT,
          status TEXT,
          created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
        
        CREATE TABLE IF NOT EXISTS memory (
          id TEXT PRIMARY KEY,
          key TEXT UNIQUE,
          value TEXT,
          type TEXT,
          created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
      `;
    }
    
    db.exec(schema);
    db.close();
    
    // Create minimal CLAUDE.md
    const claudeMd = `# Project Configuration

## Guidelines
- Verify all operations before claiming success
- Report failures honestly
- Use MCP tools for coordination
- Focus on practical implementation

## Available Tools
- mcp__ruv-swarm__memory_usage - Shared state management
- mcp__ruv-swarm__agent_spawn - Worker creation
- mcp__ruv-swarm__task_orchestrate - Task coordination
`;
    
    await fs.writeFile(join(workingDir, 'CLAUDE.md'), claudeMd);
    
    spinner.succeed('Initialization complete');
    console.log(chalk.green('\nSetup complete. You can now use:'));
    console.log(chalk.blue('  claude-flow hive-mind spawn "your task"'));
    
  } catch (error) {
    spinner.fail('Initialization failed');
    console.error(chalk.red(error.message));
    process.exit(1);
  }
}