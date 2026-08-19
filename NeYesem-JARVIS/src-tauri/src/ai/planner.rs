use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use uuid::Uuid;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PlannerConfig {
    pub max_steps: usize,
    pub allow_parallel: bool,
    pub require_confirmation: bool,
    pub rollback_on_failure: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Plan {
    pub id: String,
    pub goal: String,
    pub steps: Vec<PlanStep>,
    pub status: PlanStatus,
    pub created_at: chrono::DateTime<chrono::Utc>,
    pub updated_at: chrono::DateTime<chrono::Utc>,
    pub completed_at: Option<chrono::DateTime<chrono::Utc>>,
    pub metadata: serde_json::Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PlanStep {
    pub id: String,
    pub description: String,
    pub tool: String,
    pub parameters: serde_json::Value,
    pub dependencies: Vec<String>, // step IDs that must complete first
    pub status: StepStatus,
    pub result: Option<serde_json::Value>,
    pub error: Option<String>,
    pub started_at: Option<chrono::DateTime<chrono::Utc>>,
    pub completed_at: Option<chrono::DateTime<chrono::Utc>>,
    pub rollback_action: Option<String>,
    pub parallel_group: Option<String>, // steps with same group can run in parallel
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PlanStatus {
    Draft,
    PendingApproval,
    Running,
    Paused,
    Completed,
    Failed,
    Cancelled,
    RolledBack,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StepStatus {
    Pending,
    Running,
    Completed,
    Failed,
    Skipped,
    RolledBack,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolSpec {
    pub name: String,
    pub description: String,
    pub parameters: serde_json::Value, // JSON Schema
    pub returns: serde_json::Value,
    pub permission_tier: String, // "read", "write", "admin", "destructive"
    pub examples: Vec<ToolExample>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolExample {
    pub description: String,
    pub parameters: serde_json::Value,
    pub expected_result: serde_json::Value,
}

pub struct Planner {
    config: PlannerConfig,
    available_tools: HashMap<String, ToolSpec>,
    execution_history: Vec<Plan>,
}

impl Planner {
    pub fn new(config: PlannerConfig) -> Self {
        let mut planner = Self {
            config,
            available_tools: HashMap::new(),
            execution_history: Vec::new(),
        };
        planner.register_builtin_tools();
        planner
    }

    fn register_builtin_tools(&mut self) {
        // System information tools
        self.register_tool(ToolSpec {
            name: "get_hardware_info".to_string(),
            description: "Get current hardware snapshot (CPU, GPU, memory, disks, network)".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {},
                "additionalProperties": false
            }),
            returns: serde_json::json!({
                "type": "object",
                "properties": {
                    "system": { "type": "object" },
                    "cpus": { "type": "array" },
                    "memory": { "type": "object" },
                    "disks": { "type": "array" },
                    "networks": { "type": "array" },
                    "gpus": { "type": "array" }
                }
            }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "get_nvidia_info".to_string(),
            description: "Get NVIDIA GPU details including clocks, temps, power, utilization".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "gpu_index": { "type": "integer", "minimum": 0 }
                },
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "set_nvidia_settings".to_string(),
            description: "Apply NVIDIA GPU settings (power limit, clock offsets, fan curve, performance mode)".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "gpu_index": { "type": "integer", "minimum": 0 },
                    "power_limit_w": { "type": "number" },
                    "gpu_clock_offset_mhz": { "type": "integer" },
                    "memory_clock_offset_mhz": { "type": "integer" },
                    "fan_speed_percent": { "type": "integer", "minimum": 0, "maximum": 100 },
                    "target_temperature_c": { "type": "integer" },
                    "performance_mode": { "type": "string", "enum": ["adaptive", "prefer_maximum_performance", "prefer_consistent_performance", "minimum_power"] }
                },
                "required": ["gpu_index"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "admin".to_string(),
            examples: vec![
                ToolExample {
                    description: "Set power limit to 250W".to_string(),
                    parameters: serde_json::json!({ "gpu_index": 0, "power_limit_w": 250 }),
                    expected_result: serde_json::json!({ "success": true }),
                },
            ],
        });

        self.register_tool(ToolSpec {
            name: "search_windows_updates".to_string(),
            description: "Search for available Windows updates".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "is_installed": { "type": "boolean" },
                    "is_hidden": { "type": "boolean" },
                    "categories": { "type": "array", "items": { "type": "string" } },
                    "kb_article_id": { "type": "string" }
                },
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "install_windows_updates".to_string(),
            description: "Install selected Windows updates".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "updates": { "type": "array", "items": { "type": "object", "properties": { "update_id": { "type": "string" }, "revision_number": { "type": "integer" } }, "required": ["update_id", "revision_number"] } },
                    "accept_eula": { "type": "boolean", "default": true }
                },
                "required": ["updates"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "admin".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "get_processes".to_string(),
            description: "List all running processes with CPU, memory usage".to_string(),
            parameters: serde_json::json!({ "type": "object", "properties": {}, "additionalProperties": false }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "kill_process".to_string(),
            description: "Terminate a process by PID".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "pid": { "type": "integer", "minimum": 1 },
                    "force": { "type": "boolean", "default": false }
                },
                "required": ["pid"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "destructive".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "get_services".to_string(),
            description: "List all Windows services with status and startup type".to_string(),
            parameters: serde_json::json!({ "type": "object", "properties": {}, "additionalProperties": false }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "control_service".to_string(),
            description: "Start, stop, or restart a Windows service".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "name": { "type": "string" },
                    "action": { "type": "string", "enum": ["start", "stop", "restart"] }
                },
                "required": ["name", "action"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "write".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "read_registry".to_string(),
            description: "Read a registry key and its values".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "hive": { "type": "string", "enum": ["HKLM", "HKCU", "HKCR", "HKU", "HKCC"] },
                    "path": { "type": "string" }
                },
                "required": ["hive", "path"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "write_registry".to_string(),
            description: "Write a registry value".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "hive": { "type": "string", "enum": ["HKLM", "HKCU", "HKCR", "HKU", "HKCC"] },
                    "path": { "type": "string" },
                    "name": { "type": "string" },
                    "type": { "type": "string", "enum": ["string", "expand_string", "binary", "dword", "qword", "multi_string"] },
                    "data": { "type": "string" }
                },
                "required": ["hive", "path", "name", "type", "data"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "admin".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "get_network_adapters".to_string(),
            description: "Get network adapter information including IPs, DNS, DHCP".to_string(),
            parameters: serde_json::json!({ "type": "object", "properties": {}, "additionalProperties": false }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "set_dns_servers".to_string(),
            description: "Set DNS servers for a network adapter".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "adapter_name": { "type": "string" },
                    "servers": { "type": "array", "items": { "type": "string" } }
                },
                "required": ["adapter_name", "servers"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "admin".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "get_power_state".to_string(),
            description: "Get current power state, battery, power plan".to_string(),
            parameters: serde_json::json!({ "type": "object", "properties": {}, "additionalProperties": false }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "set_power_plan".to_string(),
            description: "Change active power plan".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "guid": { "type": "string" }
                },
                "required": ["guid"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "write".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "shutdown_system".to_string(),
            description: "Shutdown, restart, sleep, or hibernate the system".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "action": { "type": "string", "enum": ["shutdown", "restart", "sleep", "hibernate"] },
                    "force": { "type": "boolean", "default": false }
                },
                "required": ["action"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object", "properties": { "success": { "type": "boolean" } } }),
            permission_tier: "destructive".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "llm_chat".to_string(),
            description: "Send a message to the local LLM and get a response".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "model": { "type": "string" },
                    "messages": { "type": "array", "items": { "type": "object", "properties": { "role": { "type": "string", "enum": ["system", "user", "assistant"] }, "content": { "type": "string" } }, "required": ["role", "content"] } },
                    "temperature": { "type": "number", "minimum": 0, "maximum": 2 },
                    "max_tokens": { "type": "integer" },
                    "stream": { "type": "boolean", "default": false }
                },
                "required": ["model", "messages"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "transcribe_audio".to_string(),
            description: "Transcribe audio file to text using local Whisper".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "audio_path": { "type": "string" },
                    "language": { "type": "string" }
                },
                "required": ["audio_path"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "synthesize_speech".to_string(),
            description: "Convert text to speech using local TTS".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "text": { "type": "string" },
                    "voice_id": { "type": "string" },
                    "speed": { "type": "number" }
                },
                "required": ["text"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "search_memory".to_string(),
            description: "Search conversation history, documents, and knowledge base".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "query": { "type": "string" },
                    "type": { "type": "string", "enum": ["messages", "documents", "knowledge", "all"] },
                    "limit": { "type": "integer", "default": 10 }
                },
                "required": ["query"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "array" }),
            permission_tier: "read".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "run_powershell".to_string(),
            description: "Execute a PowerShell script and return output".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "script": { "type": "string" },
                    "timeout_secs": { "type": "integer", "default": 60 }
                },
                "required": ["script"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "admin".to_string(),
            examples: vec![],
        });

        self.register_tool(ToolSpec {
            name: "run_command".to_string(),
            description: "Execute a command and return output".to_string(),
            parameters: serde_json::json!({
                "type": "object",
                "properties": {
                    "command": { "type": "string" },
                    "args": { "type": "array", "items": { "type": "string" } },
                    "working_dir": { "type": "string" }
                },
                "required": ["command"],
                "additionalProperties": false
            }),
            returns: serde_json::json!({ "type": "object" }),
            permission_tier: "write".to_string(),
            examples: vec![],
        });
    }

    fn register_tool(&mut self, tool: ToolSpec) {
        self.available_tools.insert(tool.name.clone(), tool);
    }

    pub fn get_tool(&self, name: &str) -> Option<&ToolSpec> {
        self.available_tools.get(name)
    }

    pub fn list_tools(&self) -> Vec<&ToolSpec> {
        self.available_tools.values().collect()
    }

    pub async fn create_plan(&self, goal: &str, context: &str) -> Result<Plan> {
        // In production, this would use the LLM to generate a plan
        // For now, return a basic plan structure
        let plan = Plan {
            id: Uuid::new_v4().to_string(),
            goal: goal.to_string(),
            steps: vec![],
            status: PlanStatus::Draft,
            created_at: chrono::Utc::now(),
            updated_at: chrono::Utc::now(),
            completed_at: None,
            metadata: serde_json::json!({ "context": context }),
        };
        Ok(plan)
    }

    pub async fn execute_plan(&self, mut plan: Plan, confirm_callback: impl Fn(&PlanStep) -> Result<bool>) -> Result<Plan> {
        plan.status = PlanStatus::Running;
        plan.updated_at = chrono::Utc::now();

        // Build dependency graph
        let mut pending: Vec<PlanStep> = plan.steps.clone();
        let mut completed: HashMap<String, serde_json::Value> = HashMap::new();

        while !pending.is_empty() {
            // Find steps with satisfied dependencies
            let ready: Vec<_> = pending.iter()
                .filter(|step| {
                    step.dependencies.iter().all(|dep| completed.contains_key(dep))
                })
                .cloned()
                .collect();

            if ready.is_empty() {
                return Err(anyhow!("Circular dependency or missing dependency in plan"));
            }

            // Execute ready steps (parallel if allowed)
            if self.config.allow_parallel && ready.len() > 1 {
                // Group by parallel_group
                let mut groups: HashMap<String, Vec<PlanStep>> = HashMap::new();
                for step in ready {
                    let group = step.parallel_group.clone().unwrap_or_else(|| step.id.clone());
                    groups.entry(group).or_default().push(step);
                }

                for (_, group_steps) in groups {
                    // Execute group in parallel
                    let mut handles = Vec::new();
                    for mut step in group_steps {
                        let handle = tokio::spawn(async move {
                            step.started_at = Some(chrono::Utc::now());
                            step.status = StepStatus::Running;

                            // Execute step
                            let result = Self::execute_step(&step).await;
                            match result {
                                Ok(res) => {
                                    step.result = Some(res);
                                    step.status = StepStatus::Completed;
                                }
                                Err(e) => {
                                    step.error = Some(e.to_string());
                                    step.status = StepStatus::Failed;
                                }
                            }
                            step.completed_at = Some(chrono::Utc::now());
                            step
                        });
                        handles.push(handle);
                    }

                    // Wait for all
                    for handle in handles {
                        let step = handle.await?;
                        // Update plan steps
                        if let Some(plan_step) = plan.steps.iter_mut().find(|s| s.id == step.id) {
                            *plan_step = step;
                        }
                    }
                }
            } else {
                // Sequential execution
                for mut step in ready {
                    step.started_at = Some(chrono::Utc::now());
                    step.status = StepStatus::Running;

                    // Confirm if required
                    if self.config.require_confirmation {
                        let confirm = confirm_callback(&step)?;
                        if !confirm {
                            step.status = StepStatus::Skipped;
                            step.completed_at = Some(chrono::Utc::now());
                            // Update plan
                            if let Some(plan_step) = plan.steps.iter_mut().find(|s| s.id == step.id) {
                                *plan_step = step.clone();
                            }
                            continue;
                        }
                    }

                    // Execute step
                    let result = Self::execute_step(&step).await;
                    match result {
                        Ok(res) => {
                            step.result = Some(res);
                            step.status = StepStatus::Completed;
                        }
                        Err(e) => {
                            step.error = Some(e.to_string());
                            step.status = StepStatus::Failed;

                            if self.config.rollback_on_failure {
                                plan.status = PlanStatus::Failed;
                                // Rollback completed steps
                                for completed_step in &plan.steps {
                                    if completed_step.status == StepStatus::Completed {
                                        // Execute rollback
                                    }
                                }
                                plan.status = PlanStatus::RolledBack;
                                return Ok(plan);
                            }
                        }
                    }
                    step.completed_at = Some(chrono::Utc::now());

                    // Update plan
                    if let Some(plan_step) = plan.steps.iter_mut().find(|s| s.id == step.id) {
                        *plan_step = step.clone();
                    }
                    completed.insert(step.id.clone(), step.result.clone().unwrap_or_default());
                }
            }

            // Remove completed/failed steps from pending
            pending.retain(|s| s.status == StepStatus::Pending);
        }

        // Check final status
        let all_completed = plan.steps.iter().all(|s| s.status == StepStatus::Completed || s.status == StepStatus::Skipped);
        let any_failed = plan.steps.iter().any(|s| s.status == StepStatus::Failed);

        plan.status = if any_failed { PlanStatus::Failed } else if all_completed { PlanStatus::Completed } else { PlanStatus::Failed };
        plan.completed_at = Some(chrono::Utc::now());
        plan.updated_at = chrono::Utc::now();

        Ok(plan)
    }

    async fn execute_step(step: &PlanStep) -> Result<serde_json::Value> {
        // In production, this would call the actual tool via Tauri invoke
        // For now, return mock result
        Ok(serde_json::json!({ "executed": true, "step": step.id }))
    }

    pub fn add_tool(&mut self, tool: ToolSpec) {
        self.available_tools.insert(tool.name.clone(), tool);
    }
}

impl Default for PlannerConfig {
    fn default() -> Self {
        Self {
            max_steps: 50,
            allow_parallel: true,
            require_confirmation: true,
            rollback_on_failure: true,
        }
    }
}