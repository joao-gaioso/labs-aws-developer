<div align="center">

# 🧪 Lab — Serverless CRUD API com RDS PostgreSQL

![AWS](https://img.shields.io/badge/AWS-%23FF9900.svg?style=for-the-badge&logo=amazon-aws&logoColor=white)
![Python](https://img.shields.io/badge/python-3.12-3670A0?style=for-the-badge&logo=python&logoColor=ffdd54)
![PostgreSQL](https://img.shields.io/badge/postgresql-%23316192.svg?style=for-the-badge&logo=postgresql&logoColor=white)

</div>

---

## 🎯 Objetivo do Lab

> Você foi contratado para desenvolver uma **API serverless** para gerenciamento de pedidos de uma empresa fictícia de e-commerce.

### 📋 A solução deve permitir:

-  Criar pedidos
-  Consultar pedidos
-  Atualizar pedidos
-  Realizar exclusão lógica (soft delete)

> A aplicação deve ser construída utilizando serviços AWS e seguir boas práticas de segurança e arquitetura.

---

## 🎓 Objetivos de Aprendizado

Ao final deste laboratório você deverá ser capaz de:

| Categoria | Habilidades |
|-----------|-------------|
| **API** | Criar uma API REST utilizando API Gateway |
| **Compute** | Desenvolver funções Lambda em Python |
| **Database** | Integrar Lambda com banco relacional PostgreSQL |
| **Security** | Utilizar AWS Secrets Manager para armazenar credenciais |
| **Network** | Configurar acesso entre Lambda e RDS em uma VPC |
| **Network** | Configurar Security Groups corretamente |
| **Troubleshooting** | Realizar troubleshooting de conectividade |
| **Best Practices** | Implementar soft delete |
| **Performance** | Trabalhar com reutilização de conexão no Lambda |
| **Observability** | Analisar logs no CloudWatch |

---

## 🏗️ Arquitetura Esperada

<div align="center">

![Arquitetura](architecture.png)

</div>

---

## 📦 Requisitos Obrigatórios

<table>
<tr>
<td width="50%">

### ⚡ Compute
- AWS Lambda
- Runtime Python 3.12

### 🌐 API
- API Gateway HTTP API

### 🗄️ Banco de dados
- Amazon RDS PostgreSQL

</td>
<td width="50%">

### 🔐 Segurança
- AWS Secrets Manager
- IAM Role para Lambda

### 🌍 Rede
- VPC
- Subnets privadas
- Security Groups

### 📊 Observabilidade
- CloudWatch Logs

</td>
</tr>
</table>

---

## 📡 Regras de Negócio

### 📝 Criar pedido

```http
POST /orders
```

**Payload:**
```json
{
  "customer_name": "Joao",
  "product_name": "Curso AWS",
  "amount": 299.90
}
```

> ✅ **Resultado esperado:** Criar um pedido no banco.

---

### 🔍 Buscar pedido

```http
GET /orders/{id}
```

> ✅ **Resultado esperado:** Retornar os dados do pedido.

---

### ✏️ Atualizar pedido

```http
PUT /orders/{id}
```

**Payload:**
```json
{
  "customer_name": "Joao",
  "product_name": "Curso AWS Pro",
  "amount": 399.90
}
```

> ✅ **Resultado esperado:** Atualizar os dados do pedido.

---

### 🗑️ Deletar pedido

```http
DELETE /orders/{id}
```

> ⚠️ **Regra obrigatória:** Você **não pode apagar fisicamente o registro** do banco.
> 
> Implemente: **soft delete**

---

## 🗃️ Estrutura da Tabela

**Tabela:** `orders`

```sql
CREATE TABLE orders (
    order_id UUID PRIMARY KEY,
    customer_name TEXT NOT NULL,
    product_name TEXT NOT NULL,
    amount NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    deleted BOOLEAN DEFAULT FALSE
);
```

---

## 🔒 Requisitos Técnicos Obrigatórios

### 1️⃣ Credenciais do banco

<table>
<tr>
<td width="50%">

#### ❌ Proibido

```python
# NUNCA FAÇA ISSO!
password = "123456"
```

</td>
<td width="50%">

#### ✅ Obrigatório

```python
# Use AWS Secrets Manager
secret = get_secret()
```

</td>
</tr>
</table>

> 💡 A Lambda deverá buscar a secret dinamicamente.

---

### 2️⃣ Banco privado

> 🔒 O RDS **não poderá possuir acesso público**.

```
✅ Obrigatório: Private Subnet
```

---

### 3️⃣ Lambda dentro da VPC

> ⚡ A Lambda deverá estar conectada na mesma VPC do banco.

**Você deverá descobrir:**
- 🔹 Quais subnets utilizar
- 🔹 Qual Security Group configurar
- 🔹 Qual role IAM é necessária

---

### 4️⃣ Security Group

**A comunicação do RDS deve permitir acesso:**

```diff
+ ✅ Lambda → PostgreSQL (porta 5432)
- ❌ 0.0.0.0/0
```

---

### 5️⃣ Reutilização de conexão

<table>
<tr>
<td width="50%">

#### ❌ Não deve

Ser criada dentro do handler a cada execução.

</td>
<td width="50%">

#### ✅ Deve

Ser reaproveitada sempre que possível.

</td>
</tr>
</table>

> 💡 **Dica:** Cold Start vs Warm Start

---

### 6️⃣ Tratamento de Erros

| Cenário | Status Code |
|---------|-------------|
| Pedido inexistente | `404` |
| Payload inválido | `400` |
| Falha interna | `500` |

---

## ✅ Critérios de Aceite

### 🏗️ Infraestrutura

- [ ] RDS PostgreSQL criado
- [ ] Banco privado
- [ ] Secret criada
- [ ] Lambda criada
- [ ] API Gateway criado
- [ ] IAM Role funcionando
- [ ] Security Group configurado

### ⚙️ Funcionalidade

- [ ] POST funcionando
- [ ] GET funcionando
- [ ] PUT funcionando
- [ ] DELETE funcionando
- [ ] Soft delete funcionando

### 🔐 Segurança

- [ ] Sem senha hardcoded
- [ ] Uso de Secrets Manager
- [ ] Sem acesso público ao banco
- [ ] SG sem 0.0.0.0/0

### 📊 Observabilidade

- [ ] Logs aparecendo no CloudWatch
- [ ] Erros sendo registrados

---

## 🧪 Testes Obrigatórios

### Cenário 1️⃣ — Criar pedido

```bash
POST /orders
```

### Cenário 2️⃣ — Consultar pedido criado

```bash
GET /orders/{id}
```

### Cenário 3️⃣ — Atualizar pedido

```bash
PUT /orders/{id}
```

### Cenário 4️⃣ — Executar soft delete

```bash
DELETE /orders/{id}
```

### Cenário 5️⃣ — Consultar pedido deletado

**Resultado esperado:**
```json
{
  "message": "Order not found"
}
```

### Cenário 6️⃣ — Enviar payload inválido

**Exemplo:**
```json
{}
```

> ⚠️ Sistema deve tratar erro.

### Cenário 7️⃣ — Buscar pedido inexistente

**Retornar:**
```http
404 Not Found
```

---

## 🤔 Perguntas de Validação

<details>
<summary><b>1. Por que o RDS ficou em subnet privada?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>2. Por que a Lambda precisou entrar na VPC?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>3. Qual Security Group precisa liberar a porta 5432?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>4. Por que Secrets Manager é melhor do que senha hardcoded?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>5. O que pode acontecer se a Lambda abrir conexões demais com o RDS?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>6. Como resolver excesso de conexões no banco?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>7. Qual a diferença entre delete físico e soft delete?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>8. Onde investigar um erro 500 da API?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>9. Qual policy IAM permite Lambda acessar recursos dentro da VPC?</b></summary>
<br>

_Responda após completar o lab._

</details>

<details>
<summary><b>10. O que acontece se a Lambda estiver em subnet sem rota correta?</b></summary>
<br>

_Responda após completar o lab._

</details>

---

<div align="center">

**🚀 Bom laboratório!**

</div>