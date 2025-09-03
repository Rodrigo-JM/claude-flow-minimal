const fs = require('fs');

let content = fs.readFileSync('src/cli/simple-commands/hive-mind.js', 'utf8');

// Remove all emojis
content = content.replace(/[\u{1F300}-\u{1F9FF}]|[\u{2600}-\u{26FF}]|[\u{2700}-\u{27BF}]/gu, '');

// Fix Queen references
content = content.replace(/Queen coordinator/gi, 'Coordinator');
content = content.replace(/You are the Queen/gi, 'You are the coordinator');
content = content.replace(/HIVE MIND COLLECTIVE INTELLIGENCE SYSTEM/g, 'Distributed Coordination System');
content = content.replace(/collective intelligence/gi, 'distributed coordination');
content = content.replace(/greater than the sum of its parts/gi, 'coordinated effectively');
content = content.replace(/Queen-led/gi, 'Coordinator-led');
content = content.replace(/Queen/gi, 'Coordinator');

// Fix grandiose language
content = content.replace(/impressive/gi, 'functional');
content = content.replace(/amazing/gi, 'effective');
content = content.replace(/exceptional/gi, 'adequate');
content = content.replace(/extraordinary/gi, 'satisfactory');
content = content.replace(/groundbreaking/gi, 'standard');
content = content.replace(/revolutionary/gi, 'updated');

// Fix MCP tool references (if using incorrect namespace)
content = content.replace(/mcp__claude-flow__/g, 'mcp__ruv-swarm__');

// Remove celebration language
content = content.replace(/Successfully completed!/g, 'Task executed. Verification required.');
content = content.replace(/Congratulations!/g, '');
content = content.replace(/Great job!/g, 'Task complete.');
content = content.replace(/Excellent work!/g, 'Work complete.');

fs.writeFileSync('src/cli/simple-commands/hive-mind.js', content);
console.log('Fixed hive-mind.js');