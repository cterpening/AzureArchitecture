# Azure OpenAI Chat Application - Example Code

This directory contains a sample Python Flask application demonstrating the Azure OpenAI Chat Baseline architecture with RAG (Retrieval Augmented Generation) pattern.

## Overview

The application provides:
- Chat interface with conversation history
- Document retrieval using Azure AI Search
- RAG pattern for grounded responses
- Session management with Cosmos DB
- Managed identity authentication

## Prerequisites

The optional [Word export API and command-line client](../DOCUMENT_GENERATION.md) generate a cited document through the same Search and OpenAI clients used by chat.

- Python 3.11 or later
- Azure resources deployed (see parent README.md)
- Managed identity configured with appropriate permissions

## Project Structure

```
examples/
├── app.py                  # Main Flask application
├── requirements.txt        # Python dependencies
├── templates/
│   └── index.html         # Chat UI
└── README.md              # This file
```

## Installation

1. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

2. **Set environment variables:**
   ```bash
   export AZURE_OPENAI_ENDPOINT="https://your-openai.openai.azure.com/"
   export AZURE_OPENAI_DEPLOYMENT_NAME="gpt-4o"
   export AZURE_OPENAI_MODEL_NAME="gpt-4o"
   export AZURE_SEARCH_ENDPOINT="https://your-search.search.windows.net"
   export AZURE_SEARCH_INDEX_NAME="documents"
   export COSMOS_DB_ENDPOINT="https://your-cosmos.documents.azure.com:443/"
   export COSMOS_DB_DATABASE_NAME="ChatHistory"
   export COSMOS_DB_SESSIONS_CONTAINER="sessions"
   export COSMOS_DB_MESSAGES_CONTAINER="messages"
   ```

## Running Locally

1. **Run against Azure from a local development account:**
   ```bash
   az login
   python app.py
   ```

2. **Access the application:**
   ```
   http://localhost:8000
   ```

## Deploying to Azure App Service

1. **Create deployment package:**
   ```bash
   zip -r app.zip app.py requirements.txt templates/
   ```

2. **Deploy to App Service:**
   ```bash
   az webapp deployment source config-zip \
     --resource-group <resource-group-name> \
     --name <app-service-name> \
     --src app.zip
   ```

3. **Configure startup command in App Service:**
   ```
   gunicorn --bind=0.0.0.0:8000 --timeout 600 app:app
   ```

## Features

### Chat with RAG Pattern

The application implements the RAG pattern:

1. **User sends a message**
2. **Search for relevant documents** using Azure AI Search
3. **Retrieve conversation history** from Cosmos DB
4. **Build context** with search results and history
5. **Generate response** using Azure OpenAI
6. **Save messages** to Cosmos DB for future reference

### Managed Identity Authentication

The application uses Azure Managed Identity for secure, credential-free authentication to:
- Azure OpenAI Service
- Azure Cognitive Search
- Azure Cosmos DB

### Session Management

- Each chat session is tracked in Cosmos DB
- Conversation history is maintained per session
- The browser keeps the session ID for the current page. An API client can continue a session by supplying its previous session and user IDs.

## API Endpoints

### GET /
Returns the chat interface HTML page.

### GET /health
Health check endpoint.

**Response:**
```json
{
  "status": "healthy"
}
```

### POST /api/chat
Send a chat message and receive a response.

**Request:**
```json
{
  "message": "What is Azure OpenAI?",
  "session_id": "optional-session-id",
  "user_id": "optional-user-id"
}
```

**Response:**
```json
{
  "session_id": "abc-123",
  "message": "Azure OpenAI is...",
  "sources": [
    {
      "title": "Azure OpenAI Documentation",
      "url": "https://..."
    }
  ]
}
```

## Configuration

### Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `AZURE_OPENAI_ENDPOINT` | Azure OpenAI endpoint URL | Yes |
| `AZURE_OPENAI_DEPLOYMENT_NAME` | GPT model deployment name | Yes |
| `AZURE_OPENAI_MODEL_NAME` | Underlying model ID. Defaults to `gpt-4o`. For a GPT-5.1 test deployment, use `gpt-5.1` and supply that deployment's alias separately. | No |
| `AZURE_OPENAI_API_VERSION` | Defaults to the Azure v1 endpoint. An explicitly configured dated version selects the versioned Azure client for an existing deployment. | No |
| `AZURE_SEARCH_ENDPOINT` | Cognitive Search endpoint | Yes |
| `AZURE_SEARCH_INDEX_NAME` | Search index name | No (default: documents) |
| `COSMOS_DB_ENDPOINT` | Cosmos DB endpoint | Yes |
| `COSMOS_DB_DATABASE_NAME` | Database name | Yes |
| `COSMOS_DB_SESSIONS_CONTAINER` | Sessions container | Yes |
| `COSMOS_DB_MESSAGES_CONTAINER` | Messages container | Yes |
| `MAX_CONVERSATION_HISTORY` | Max messages in context | No (default: 10) |
| `SEARCH_TOP_K` | Number of search results | No (default: 5) |

## Customization

### Modify System Prompt

Edit the `build_messages()` function in `app.py`:

```python
system_message = {
    'role': 'system',
    'content': 'Your custom system prompt here...'
}
```

### Adjust Search Parameters

Modify the `search_documents()` function:

```python
results = search_client.search(
    search_text=query,
    top=10,  # Increase results
    select=['id', 'title', 'content', 'url', 'metadata']
)
```

### Change UI Styling

Edit `templates/index.html` to customize the chat interface appearance.

## Troubleshooting

### Authentication Errors

Ensure managed identity has the following roles:
- Cognitive Services OpenAI User (Azure OpenAI)
- Search Index Data Reader (Cognitive Search)
- Cosmos DB Built-in Data Contributor (Cosmos DB)

### Search Returns No Results

1. Verify the search index exists and contains documents
2. Check the index name matches `AZURE_SEARCH_INDEX_NAME`
3. Ensure documents are properly indexed

### Cosmos DB Connection Issues

1. Verify the Cosmos DB endpoint is correct
2. Check that database and containers exist
3. Ensure managed identity has appropriate permissions

## Production Considerations

The demo accepts a browser-supplied user ID. Before exposing chat history to real users, authenticate requests and derive that ID from the verified identity. The local tests cover the API and database query using mocked services. Run `python -m unittest discover -s tests` in this directory after installing the example requirements.

1. **Add authentication** - Implement user authentication (Azure AD, etc.)
2. **Rate limiting** - Add rate limiting to prevent abuse
3. **Caching** - Cache search results and embeddings
4. **Monitoring** - Add Application Insights telemetry
5. **Error handling** - Improve error messages and logging
6. **Content safety** - Integrate Azure Content Safety for moderation
7. **Load testing** - Test with expected user load

## License

This example code is provided as-is for demonstration purposes.
