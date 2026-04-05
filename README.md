# AWS API Gateway + Lambda Authorizer + Custom Domain - Infrastructure as Code

Repositorio Terraform para provisionamento de um **AWS API Gateway** (REST ou HTTP) com **Lambda Authorizer**, **Custom Domain** (Route53 + ACM), e documentacao **OpenAPI 3.0**.

## Arquitetura

```
                         ┌─────────────────────┐
                         │    OpenAPI Spec      │
                         │  (openapi.yaml)      │
                         └──────────┬───────────┘
                                    │
                                    ▼
┌──────────────┐     ┌──────────────────────────┐     ┌─────────────────┐
│   Route53    │────▶│     API Gateway          │────▶│  Backend        │
│  (DNS)       │     │   Custom Domain          │     │  (Lambda, ECS,  │
│              │     │   + ACM Cert             │     │   EC2, etc.)    │
└──────────────┘     └──────────┬───────────────┘     └─────────────────┘
                                │
                                │ Authorization
                                ▼
                     ┌──────────────────────────┐
                     │   Lambda Authorizer      │
                     │  (JWT / Static Token)    │
                     └──────────────────────────┘
```

## Recursos Provisionados

- **API Gateway** (REST API v1 ou HTTP API v2) definido via **OpenAPI 3.0 spec**
- **Lambda Authorizer** com suporte a validacao JWT (HS256) e tokens estaticos
- **Stage** com access logging e throttling
- **ACM Certificate** com validacao DNS automatica
- **Custom Domain** com base path mapping
- **Route53 A Record** (alias) apontando para o API Gateway
- **CloudWatch Log Groups** para access logs e logs da Lambda
- **IAM Roles** para API Gateway (CloudWatch + invocar Lambda) e Lambda (execucao)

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

   # Configurar autenticacao da Lambda Authorizer
   authorizer_environment_variables = {
     LOG_LEVEL    = "INFO"
     TOKEN_SECRET = "seu-secret-jwt-aqui"
   }
   ```

4. Inicialize e aplique:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Documentacao OpenAPI

A API e definida via especificacao **OpenAPI 3.0** no arquivo `openapi.yaml`. Essa especificacao e usada diretamente pelo API Gateway (REST) atraves do atributo `body`, garantindo que a documentacao e a implementacao estejam sempre sincronizadas.

### Endpoints Definidos

| Metodo | Path | Autorizacao | Descricao |
|---|---|---|---|
| `GET` | `/` | Nenhuma | Health check |
| `POST` | `/auth/token` | Nenhuma | Gerar token de autenticacao |
| `GET` | `/api/resources` | Lambda Authorizer | Listar recursos |
| `POST` | `/api/resources` | Lambda Authorizer | Criar recurso |
| `GET` | `/api/resources/{resourceId}` | Lambda Authorizer | Obter recurso por ID |
| `PUT` | `/api/resources/{resourceId}` | Lambda Authorizer | Atualizar recurso |
| `DELETE` | `/api/resources/{resourceId}` | Lambda Authorizer | Deletar recurso |

### Usando a Spec OpenAPI

A especificacao pode ser importada em ferramentas como:
- **Swagger UI** / **Swagger Editor**
- **Postman** (importar como OpenAPI 3.0)
- **Insomnia**

## Lambda Authorizer

A Lambda Authorizer valida tokens no header `Authorization` e retorna uma policy IAM que permite ou nega acesso aos endpoints protegidos.

### Metodos de Validacao

#### 1. JWT (Recomendado para producao)

Configure a variavel `TOKEN_SECRET` com a chave secreta usada para assinar tokens JWT (algoritmo HS256):

```hcl
authorizer_environment_variables = {
  TOKEN_SECRET = "sua-chave-secreta-jwt"
  LOG_LEVEL    = "INFO"
}
```

Exemplo de requisicao:
```bash
curl -H "Authorization: Bearer <jwt-token>" https://api.exemplo.com/api/resources
```

#### 2. Token Estatico (Para desenvolvimento/testes)

Configure a variavel `VALID_TOKENS` com uma lista de tokens validos separados por virgula:

```hcl
authorizer_environment_variables = {
  VALID_TOKENS = "dev-token-1,dev-token-2"
  LOG_LEVEL    = "INFO"
}
```

### Fluxo de Autorizacao

```
1. Cliente envia requisicao com header "Authorization: Bearer <token>"
2. API Gateway extrai o token e invoca a Lambda Authorizer
3. Lambda valida o token (JWT ou estatico)
4. Lambda retorna uma IAM Policy (Allow/Deny)
5. API Gateway cacheia a policy (TTL configuravel) e permite/nega acesso
```

## Variaveis

### Gerais

| Variavel | Descricao | Default |
|---|---|---|
| `aws_region` | Regiao AWS | `us-east-1` |
| `project_name` | Nome do projeto | - |
| `environment` | Ambiente (dev, staging, production) | `dev` |

### API Gateway

| Variavel | Descricao | Default |
|---|---|---|
| `api_name` | Nome do API Gateway | - |
| `api_description` | Descricao da API | `API Gateway managed by Terraform` |
| `api_protocol_type` | Tipo de API: `REST` ou `HTTP` | `REST` |
| `stage_name` | Nome do stage | `v1` |
| `endpoint_type` | Tipo de endpoint: `EDGE`, `REGIONAL`, `PRIVATE` | `REGIONAL` |

### Custom Domain

| Variavel | Descricao | Default |
|---|---|---|
| `domain_name` | Dominio customizado | - |
| `hosted_zone_id` | ID da hosted zone no Route53 | - |
| `base_path` | Base path mapping | `""` (raiz) |

### Lambda Authorizer

| Variavel | Descricao | Default |
|---|---|---|
| `authorizer_lambda_timeout` | Timeout da Lambda (segundos) | `10` |
| `authorizer_lambda_memory` | Memoria da Lambda (MB) | `128` |
| `authorizer_ttl_seconds` | TTL do cache do authorizer (segundos) | `300` |
| `authorizer_environment_variables` | Variaveis de ambiente da Lambda | `{ LOG_LEVEL = "INFO" }` |

### Throttling & Logging

| Variavel | Descricao | Default |
|---|---|---|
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
| `lambda_authorizer_arn` | ARN da Lambda authorizer |
| `lambda_authorizer_function_name` | Nome da funcao Lambda authorizer |
| `lambda_authorizer_invoke_arn` | Invoke ARN da Lambda authorizer |
| `lambda_authorizer_role_arn` | ARN do IAM role da Lambda authorizer |

## Exemplos

### REST API com JWT Authorizer

```hcl
api_protocol_type = "REST"
endpoint_type     = "REGIONAL"
domain_name       = "api.exemplo.com"

authorizer_environment_variables = {
  TOKEN_SECRET = "meu-secret-jwt"
  LOG_LEVEL    = "INFO"
}
```

### REST API com Token Estatico (dev)

```hcl
api_protocol_type = "REST"
endpoint_type     = "REGIONAL"
domain_name       = "api-dev.exemplo.com"

authorizer_environment_variables = {
  VALID_TOKENS = "dev-token-123,test-token-456"
  LOG_LEVEL    = "DEBUG"
}
```

### HTTP API

```hcl
api_protocol_type = "HTTP"
domain_name       = "api.exemplo.com"

authorizer_environment_variables = {
  TOKEN_SECRET = "meu-secret-jwt"
  LOG_LEVEL    = "INFO"
}
```

## Estrutura do Repositorio

```
.
├── api_gateway.tf           # API Gateway (REST via OpenAPI + HTTP) + CloudWatch + IAM
├── custom_domain.tf         # ACM Certificate + Custom Domain + Route53
├── lambda_authorizer.tf     # Lambda Authorizer + IAM + Permissions
├── lambda/
│   └── authorizer/
│       └── index.py         # Codigo da Lambda Authorizer (Python 3.12)
├── openapi.yaml             # Especificacao OpenAPI 3.0 da API
├── outputs.tf               # Outputs
├── providers.tf             # AWS Providers
├── variables.tf             # Variaveis de entrada
├── versions.tf              # Versoes do Terraform e providers
├── terraform.tfvars.example # Exemplo de variaveis
└── README.md                # Documentacao
```

## Proximos Passos

Apos o provisionamento, voce pode:

1. **Substituir integrações MOCK** - Conecte Lambda functions, ALB, ou outros backends reais nos endpoints do OpenAPI
2. **Configurar WAF** - Adicione um Web Application Firewall para protecao
3. **Habilitar caching** - Configure cache no API Gateway para melhor performance
4. **Adicionar Cognito** - Combine Lambda Authorizer com Cognito User Pools
5. **Configurar CORS** - Adicione headers CORS na especificacao OpenAPI

## Licenca

MIT
