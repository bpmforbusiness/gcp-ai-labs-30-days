variable "project_id" {
  type        = string
  description = "Google Cloud project ID"
}

variable "region" {
  type        = string
  default     = "us-central1"
  description = "Region for the Cloud Run Instance, bucket and secrets"
}

variable "hermes_image_tag" {
  type        = string
  default     = "v0.23.4"
  description = "Tag of docker.io/nousresearch/hermes-agent to pin. Never use :main for a lab you want to be reproducible."
}

variable "model" {
  type        = string
  default     = "gemini-3.8-flash"
  description = "Default model ID written into config.yaml"
}

variable "model_provider" {
  type        = string
  default     = "gemini"
  description = "Hermes provider id: gemini, anthropic, deepseek, openrouter, openai ..."
}

variable "model_base_url" {
  type        = string
  default     = ""
  description = "Optional base_url override. Leave empty for hosted providers."
}

variable "model_api_key" {
  type        = string
  sensitive   = true
  description = "API key for the chosen provider"
}

variable "model_api_key_env" {
  type        = string
  default     = "GEMINI_API_KEY"
  description = "Environment variable name Hermes reads for this provider. Must match var.model_provider: GEMINI_API_KEY, ANTHROPIC_API_KEY, DEEPSEEK_API_KEY, OPENROUTER_API_KEY, OPENAI_API_KEY."
}

variable "telegram_bot_token" {
  type        = string
  default     = ""
  sensitive   = true
  description = "(Optional) Telegram bot HTTP API token from @BotFather"
}

variable "telegram_user_id" {
  type        = string
  default     = ""
  description = "(Optional) Your numeric Telegram user ID. Required for the allowlist — without it the bot answers nobody."
}
