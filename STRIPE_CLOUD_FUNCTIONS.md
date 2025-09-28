# Stripe Cloud Functions - PsyConnect

Este documento descreve as Cloud Functions do Firebase necessárias para implementar o sistema seguro de pagamentos do PsyConnect.

## Funções Necessárias

### 1. createOnboardingLink
**Propósito**: Criar link de onboarding do Stripe Connect para doutores

**Parâmetros**:
```typescript
{
  doctorId: string,
  email: string
}
```

**Resposta**:
```typescript
{
  success: boolean,
  onboardingUrl?: string,
  accountId?: string,
  error?: string
}
```

**Implementação**:
- Criar conta Stripe Connect para o doutor
- Gerar link de onboarding
- Salvar accountId no Firestore (`doutores/{doctorId}`)
- Retornar URL de onboarding

### 2. createPaymentIntent
**Propósito**: Criar PaymentIntent seguro para consultas

**Parâmetros**:
```typescript
{
  doctorId: string,
  patientId: string,
  amount: number, // em centavos
  currency: string // "eur"
}
```

**Resposta**:
```typescript
{
  success: boolean,
  clientSecret?: string,
  paymentIntentId?: string,
  error?: string
}
```

**Implementação**:
- Buscar accountId do doutor no Firestore
- Calcular taxa da plataforma (10%)
- Criar PaymentIntent com application_fee_amount
- Retornar client_secret para o app

### 3. createCheckoutSession
**Propósito**: Criar sessão de checkout web como fallback

**Parâmetros**:
```typescript
{
  doctorId: string,
  appointmentId: string
}
```

**Resposta**:
```typescript
{
  success: boolean,
  checkoutUrl?: string,
  error?: string
}
```

**Implementação**:
- Buscar dados da consulta no Firestore
- Buscar accountId do doutor
- Criar Checkout Session com application_fee_amount
- Configurar URLs de sucesso/cancelamento
- Retornar URL da sessão

### 4. checkPaymentStatus
**Propósito**: Verificar status de pagamento

**Parâmetros**:
```typescript
{
  paymentIntentId: string
}
```

**Resposta**:
```typescript
{
  success: boolean,
  status?: string, // "succeeded", "processing", "failed"
  error?: string
}
```

**Implementação**:
- Consultar PaymentIntent no Stripe
- Retornar status atual

## Configuração Necessária

### Variáveis de Ambiente
```
STRIPE_SECRET_KEY=sk_test_...
STRIPE_WEBHOOK_SECRET=whsec_...
```

### Dependências
```json
{
  "stripe": "^latest",
  "firebase-functions": "^latest",
  "firebase-admin": "^latest"
}
```

## Segurança

### Validações Obrigatórias
1. **Autenticação**: Verificar se usuário está autenticado
2. **Autorização**: Verificar se usuário tem permissão para a operação
3. **Validação de dados**: Sanitizar e validar todos os parâmetros
4. **Rate limiting**: Implementar limites de taxa para evitar abuso

### Exemplo de Validação
```typescript
// Verificar autenticação
const uid = context.auth?.uid;
if (!uid) {
  throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated');
}

// Verificar se é o doutor correto para onboarding
if (data.doctorId !== uid) {
  throw new functions.https.HttpsError('permission-denied', 'Unauthorized');
}
```

## Webhooks do Stripe

### payment_intent.succeeded
- Atualizar status da consulta no Firestore
- Enviar notificação para doutor e paciente
- Criar registro de pagamento

### account.updated
- Atualizar status de onboarding do doutor
- Notificar doutor sobre conclusão do setup

## Estrutura do Firestore

### Coleção `doutores`
```typescript
{
  stripeAccountId: string,
  stripeConfigured: boolean,
  onboardingCompleted: boolean
}
```

### Coleção `appointments`
```typescript
{
  paymentIntentId?: string,
  paymentStatus: "pending" | "paid" | "failed",
  amount: number,
  platformFee: number
}
```

## Deploy

```bash
# Instalar dependências
npm install

# Deploy das funções
firebase deploy --only functions

# Deploy com configuração de ambiente
firebase functions:config:set stripe.secret_key="sk_test_..."
firebase deploy --only functions
```

## Monitoramento

- Logs das Cloud Functions no Firebase Console
- Dashboard do Stripe para monitorar pagamentos
- Alertas para falhas de pagamento
- Métricas de performance das funções