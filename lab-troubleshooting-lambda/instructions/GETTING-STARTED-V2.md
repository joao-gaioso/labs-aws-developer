<div align="center">

# Lab — Troubleshooting Lambda, IAM, SQS e SSM

![AWS](https://img.shields.io/badge/AWS-%23FF9900.svg?style=for-the-badge&logo=amazon-aws&logoColor=white)
![Python](https://img.shields.io/badge/python-3.12-3670A0?style=for-the-badge&logo=python&logoColor=ffdd54)
![Terraform](https://img.shields.io/badge/terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)

</div>

---

## Objetivo do Lab

> Você assumiu o suporte de um sistema de processamento de pedidos que está **completamente quebrado em produção**.
>
> O sistema foi entregue por um desenvolvedor que saiu da empresa. A infraestrutura foi provisionada via Terraform, mas **ninguém testou antes de ir para produção**.

### O sistema deveria:

- Receber arquivos JSON de pedidos em um bucket S3
- Processar e validar cada pedido via Lambda
- Enviar o resultado para uma fila SQS
- Consumir a fila e enviar notificações via HTTP

> **Nada disso está funcionando.** Sua missão é encontrar e corrigir todos os bugs.

---

## Objetivos de Aprendizado

Ao final deste laboratório você deverá ser capaz de:

| Categoria | Habilidades |
|-----------|-------------|
| **IAM** | Diagnosticar erros de permissão via CloudWatch e AWS CLI |
| **IAM** | Corrigir políticas IAM com o princípio de least privilege |
| **Lambda** | Identificar e corrigir configurações incorretas de timeout |
| **Lambda** | Entender a relação entre Lambda timeout e SQS visibility timeout |
| **S3** | Configurar resource-based policies para triggers de Lambda |
| **SQS** | Diagnosticar mensagens presas em DLQ |
| **SSM** | Integrar Lambda com Parameter Store de forma segura |
| **Observability** | Usar CloudWatch Logs para investigar falhas |
| **Terraform** | Corrigir infraestrutura como código |

---

## Arquitetura do Sistema

```
S3 Bucket          Lambda            SQS Queue
(events)    --->   (processor)  --->  (results)   --->  Lambda
incoming/                                               (notifier)
*.json                                                      |
                                                            v
                                                   SSM Parameter Store
                                                   (endpoint, retries)
```

---

## Pre-requisitos

<table>
<tr>
<td width="50%">

### Ferramentas
- Terraform >= 1.6
- AWS CLI configurado
- Python 3.12

</td>
<td width="50%">

### AWS
- Bucket S3 para o Terraform backend
- Permissoes para criar Lambda, IAM, S3, SQS, SSM

</td>
</tr>
</table>

---

## Setup Inicial

### 1. Criar o bucket de backend

```bash
aws s3 mb s3://SEU-BUCKET-TFSTATE --region us-east-1
```

### 2. Configurar o backend

Edite `terraform/backend.tf` e substitua `SUBSTITUA-PELO-SEU-BUCKET-TFSTATE` pelo nome do bucket criado.

### 3. Provisionar a infraestrutura quebrada

```bash
cd terraform
terraform init
terraform apply
```

### 4. Fazer upload do evento de teste

```bash
terraform output upload_test_event_command
# Execute o comando gerado
```

---

## Os Bugs

A infraestrutura tem **6 bugs intencionais** distribuidos entre IAM, Lambda e configuracoes de servico.

> Nao leia as dicas antes de tentar. Use CloudWatch Logs e AWS CLI para investigar cada falha.

---

### Bug 1 — Lambda processor nao consegue ler o arquivo do S3

**Sintoma:** Apos o upload do arquivo, a Lambda e invocada mas falha imediatamente.

**Onde investigar:**
```bash
aws logs tail $(terraform output -raw processor_log_group) --follow
```

**O que voce deve encontrar no log:**

```
An error occurred (AccessDenied) when calling the GetObject operation
```

<details>
<summary>Dica</summary>

Verifique a politica IAM do role da Lambda processor.
Qual acao esta configurada para o S3? E a acao correta para **ler** um objeto?

</details>

---

### Bug 2 — Lambda processor nao consegue enviar para o SQS

**Sintoma:** Mesmo apos corrigir o Bug 1, a Lambda falha ao tentar enviar o resultado para a fila.

**Onde investigar:**
```bash
aws logs tail $(terraform output -raw processor_log_group) --follow
```

**O que voce deve encontrar no log:**

```
An error occurred (AccessDenied) when calling the SendMessage operation
```

<details>
<summary>Dica</summary>

A `aws_sqs_queue_policy` no `sqs.tf` define quem pode enviar mensagens do ponto de vista da fila.
Mas a Lambda tambem precisa de permissao **no seu proprio IAM role** para chamar a API do SQS.
Sao duas camadas de permissao independentes.

</details>

---

### Bug 3 — S3 nao consegue invocar a Lambda

**Sintoma:** O upload do arquivo no S3 nao dispara a Lambda. Nenhum log aparece no CloudWatch.

**Onde investigar:**
```bash
aws s3api get-bucket-notification-configuration \
  --bucket $(terraform output -raw s3_bucket_name)

aws lambda get-policy \
  --function-name $(terraform output -raw processor_function_name)
```

<details>
<summary>Dica</summary>

O S3 precisa de permissao para **invocar** a Lambda. Essa permissao e uma resource-based policy na Lambda, nao no IAM role.
Verifique o `source_arn` na `aws_lambda_permission`.
O S3 envia eventos para objetos especificos — o ARN precisa refletir isso.

</details>

---

### Bug 4 — Mensagens acumulando na DLQ da fila SQS

**Sintoma:** A Lambda notifier e invocada mas as mensagens nunca sao deletadas da fila e acabam na DLQ.

**Onde investigar:**
```bash
aws sqs get-queue-attributes \
  --queue-url $(terraform output -raw results_dlq_url) \
  --attribute-names ApproximateNumberOfMessages

aws logs tail $(terraform output -raw notifier_log_group) --follow
```

**O que voce deve encontrar no log:**

```
Task timed out after 3.00 seconds
```

<details>
<summary>Dica</summary>

Quando uma Lambda e triggerada por SQS, o SQS mantem a mensagem invisivel durante o `visibility_timeout`.
Se a Lambda nao terminar dentro do seu proprio timeout, o SQS torna a mensagem visivel novamente e ela e reprocessada.
Qual e a relacao correta entre Lambda timeout e SQS visibility timeout?

</details>

---

### Bug 5 — Lambda notifier nao consegue ler parametros do SSM

**Sintoma:** Mesmo com o timeout corrigido, a Lambda notifier falha ao iniciar.

**Onde investigar:**
```bash
aws logs tail $(terraform output -raw notifier_log_group) --follow
```

**O que voce deve encontrar no log:**

```
An error occurred (AccessDeniedException) when calling the GetParameter operation
```

<details>
<summary>Dica</summary>

A Lambda notifier le dois parametros do SSM Parameter Store.
Verifique o IAM role da notifier — existe alguma policy que concede acesso ao SSM?
Procure no `iam.tf` por um bloco comentado.

</details>

---

### Bug 6 — Lambda processor com timeout insuficiente

**Sintoma:** Arquivos maiores falham com timeout, mas arquivos pequenos funcionam.

**Onde investigar:**
```bash
aws logs tail $(terraform output -raw processor_log_group) --follow
```

**O que voce deve encontrar no log:**

```
Task timed out after 3.00 seconds
```

<details>
<summary>Dica</summary>

O processamento inclui uma etapa que pode levar ate 15s dependendo do tamanho do arquivo.
Qual e o timeout atual da Lambda processor? E suficiente?
Qual e o timeout maximo de uma Lambda?

</details>

---

## Criterios de Aceite

### IAM

- [ ] Lambda processor consegue fazer `GetObject` no S3
- [ ] Lambda processor consegue fazer `SendMessage` no SQS
- [ ] Lambda notifier consegue fazer `GetParameter` no SSM
- [ ] Nenhum role usa `*` em `Resource`

### Lambda

- [ ] Timeout da processor adequado ao tempo de processamento
- [ ] Timeout da notifier menor que o SQS visibility timeout
- [ ] S3 consegue invocar a Lambda processor

### SQS

- [ ] Mensagens nao acumulam na DLQ apos as correcoes
- [ ] Mensagens sao deletadas apos processamento bem-sucedido

### Terraform

- [ ] `terraform apply` sem erros apos todas as correcoes
- [ ] State armazenado no backend S3

### Observabilidade

- [ ] Logs de sucesso visiveis no CloudWatch para ambas as Lambdas
- [ ] Nenhum erro de `AccessDenied` nos logs

---

## Roteiro de Testes

### Passo 1 — Provisionar e fazer upload

```bash
cd terraform && terraform apply
terraform output upload_test_event_command
# Execute o comando gerado
```

### Passo 2 — Observar os logs

```bash
# Terminal 1 — processor
aws logs tail $(terraform output -raw processor_log_group) --follow

# Terminal 2 — notifier
aws logs tail $(terraform output -raw notifier_log_group) --follow
```

### Passo 3 — Identificar o primeiro erro, corrigir e aplicar

```bash
terraform apply
```

### Passo 4 — Repetir ate todos os bugs estarem corrigidos

### Passo 5 — Verificar que a DLQ esta vazia

```bash
aws sqs get-queue-attributes \
  --queue-url $(terraform output -raw results_dlq_url) \
  --attribute-names ApproximateNumberOfMessages
```

> Resultado esperado: `"ApproximateNumberOfMessages": "0"`

### Passo 6 — Verificar o fluxo completo

```bash
aws s3 cp ../events/order_event.json \
  s3://$(terraform output -raw s3_bucket_name)/incoming/order_event_2.json
```

---

## Perguntas de Validacao

<details>
<summary><b>1. Qual a diferenca entre uma IAM policy baseada em identidade e uma resource-based policy? Cite um exemplo de cada no lab.</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>2. Por que a aws_sqs_queue_policy sozinha nao era suficiente para a Lambda enviar mensagens?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>3. O que acontece com uma mensagem SQS quando a Lambda que a processa ultrapassa o timeout?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>4. Qual a regra de ouro entre Lambda timeout e SQS visibility timeout?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>5. Por que o source_arn na aws_lambda_permission precisa do sufixo /* para eventos S3?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>6. Qual a diferenca entre SSM String e SecureString? Quando usar cada um?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>7. Como o Terraform backend em S3 protege o state file? O que acontece se dois desenvolvedores rodarem apply ao mesmo tempo sem DynamoDB locking?</b></summary>
<br>

_Responda apos completar o lab._

</details>

<details>
<summary><b>8. Como voce usaria o IAM Policy Simulator para validar permissoes antes de aplicar?</b></summary>
<br>

_Responda apos completar o lab._

</details>

---

<div align="center">

**Bom laboratório!**

</div>
