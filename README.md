# AWS API Gateway + Custom Domain - Infrastructure as Code

Repositorio Terraform para provisionamento de um **AWS API Gateway** (REST ou HTTP) com **Custom Domain**, certificado ACM e DNS via Route53.

## Arquitetura

```
┌──────────────┐     ┌──────────────────┐     ┌─────────────────┐
│   Route53    │────▶│  API Gateway     │────▶│  Backend        │
│  (DNS)       │     │  Custom Domain   │     │  (Lambda, ECS,  │
│              │     │  + ACM Cert      │     │   EC2, etc.)    │
└──────────────┘     └──────────────────┘     └─────────────────┘
```

## Recursos Provisionados

- **API Gateway** (REST API v1 ou HTTP API v2)
- **Stage** com access logging e throttling
- **ACM Certificate** com validacao DNS automatica
- **Custom Domain** com base path mapping
- **Route53 A Record** (alias) apontando para o API Gateway
- **CloudWatch Log Group** para access logs
- **IAM Role** para API Gateway escrever logs no CloudWatch

## Pre-requisitos

- [Terraform](https://www.terraform.io/downloads) >= 1.5.0
- AWS CLI configurado com credenciais
- Hosted Zone existente no Route53
- Dominio registrado e apontando para os nameservers do Route53

## Uso Rapido

1. Clone o repositorio:
   ```bash
   git clone <repo-url>
   cd aws-infra-api-gateway
   ```

2. Copie o arquivo de variaveis de exemplo:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. Edite `terraform.tfvars` com seus valores:
   ```hcl
   project_name   = "meu-projeto"
   environment    = "dev"
   api_name       = "minha-api"
   domain_name    = "api.meudominio.com"
   hosted_zone_id = "Z0123456789ABCDEFGHIJ"
   ```

4. Inicialize e aplique:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Variaveis

| Variavel | Descricao | Default |
|---|---|---|
| `aws_region` | Regiao AWS | `us-east-1` |
| `project_name` | Nome do projeto | - |
| `environment` | Ambiente (dev, staging, production) | `dev` |
| `api_name` | Nome do API Gateway | - |
| `api_description` | Descricao da API | `API Gateway managed by Terraform` |
| `api_protocol_type` | Tipo de API: `REST` ou `HTTP` | `REST` |
| `stage_name` | Nome do stage | `v1` |
| `endpoint_type` | Tipo de endpoint: `EDGE`, `REGIONAL`, `PRIVATE` | `REGIONAL` |
| `domain_name` | Dominio customizado | - |
| `hosted_zone_id` | ID da hosted zone no Route53 | - |
| `base_path` | Base path mapping | `""` (raiz) |
| `throttling_rate_limit` | Limite de requisicoes/segundo | `100` |
| `throttling_burst_limit` | Limite de burst | `50` |
| `access_log_retention_days` | Retencao de logs (dias) | `30` |

## Outputs

| Output | Descricao |
|---|---|
| `api_gateway_id` | ID do API Gateway |
| `api_gateway_invoke_url` | URL de invocacao do stage |
| `custom_domain_url` | URL completa via custom domain |
| `acm_certificate_arn` | ARN do certificado ACM |
| `cloudwatch_log_group_name` | Nome do log group |

## Exemplos

### REST API com endpoint Regional

```hcl
api_protocol_type = "REST"
endpoint_type     = "REGIONAL"
domain_name       = "api.exemplo.com"
```

### HTTP API

```hcl
api_protocol_type = "HTTP"
domain_name       = "api.exemplo.com"
```

### REST API com endpoint Edge (CloudFront)

```hcl
api_protocol_type = "REST"
endpoint_type     = "EDGE"
domain_name       = "api.exemplo.com"
```

## Estrutura do Repositorio

```
.
├── api_gateway.tf           # API Gateway (REST e HTTP) + CloudWatch + IAM
├── custom_domain.tf         # ACM Certificate + Custom Domain + Route53
├── outputs.tf               # Outputs
├── providers.tf             # AWS Providers
├── variables.tf             # Variaveis de entrada
├── versions.tf              # Versoes do Terraform e providers
├── terraform.tfvars.example # Exemplo de variaveis
└── README.md                # Documentacao
```

## Proximos Passos

Apos o provisionamento, voce pode:

1. **Adicionar integracoes** - Conecte Lambda functions, ALB, ou outros backends
2. **Configurar WAF** - Adicione um Web Application Firewall para protecao
3. **Habilitar caching** - Configure cache no API Gateway para melhor performance
4. **Adicionar autorizadores** - Configure Cognito ou Lambda authorizers

## Licenca

MIT
