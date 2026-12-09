"""
Azure OpenAI Chat Application with RAG Pattern
This is a sample Flask application demonstrating chat with document retrieval.
"""

import os
import logging
from functools import lru_cache
from flask import Flask, request, jsonify, render_template
from azure.identity import DefaultAzureCredential, get_bearer_token_provider
from openai import AzureOpenAI, OpenAI
from azure.search.documents import SearchClient
from azure.cosmos import CosmosClient
from datetime import datetime, timezone
import uuid

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Initialize Flask app
app = Flask(__name__)

# Configuration from environment variables
AZURE_OPENAI_ENDPOINT = os.getenv('AZURE_OPENAI_ENDPOINT')
AZURE_OPENAI_DEPLOYMENT_NAME = os.getenv('AZURE_OPENAI_DEPLOYMENT_NAME')
AZURE_OPENAI_MODEL_NAME = os.getenv('AZURE_OPENAI_MODEL_NAME', 'gpt-4o')
AZURE_OPENAI_API_VERSION = os.getenv('AZURE_OPENAI_API_VERSION', 'v1')
AZURE_SEARCH_ENDPOINT = os.getenv('AZURE_SEARCH_ENDPOINT')
AZURE_SEARCH_INDEX_NAME = os.getenv('AZURE_SEARCH_INDEX_NAME', 'documents')
COSMOS_DB_ENDPOINT = os.getenv('COSMOS_DB_ENDPOINT')
COSMOS_DB_DATABASE_NAME = os.getenv('COSMOS_DB_DATABASE_NAME')
COSMOS_DB_SESSIONS_CONTAINER = os.getenv('COSMOS_DB_SESSIONS_CONTAINER')
COSMOS_DB_MESSAGES_CONTAINER = os.getenv('COSMOS_DB_MESSAGES_CONTAINER')
MAX_CONVERSATION_HISTORY = int(os.getenv('MAX_CONVERSATION_HISTORY', '10'))
SEARCH_TOP_K = int(os.getenv('SEARCH_TOP_K', '5'))

# Initialize Azure clients with managed identity
credential = DefaultAzureCredential()

@lru_cache(maxsize=1)
def get_openai_client():
    if not AZURE_OPENAI_ENDPOINT:
        raise ValueError("Set AZURE_OPENAI_ENDPOINT to the Azure OpenAI resource endpoint.")
    if AZURE_OPENAI_API_VERSION == "v1":
        endpoint = AZURE_OPENAI_ENDPOINT.rstrip("/")
        if not endpoint.endswith("/openai/v1"):
            endpoint += "/openai/v1"
        return OpenAI(
            base_url=endpoint + "/",
            api_key=get_bearer_token_provider(credential, "https://ai.azure.com/.default"),
        )
    return AzureOpenAI(
        azure_endpoint=AZURE_OPENAI_ENDPOINT,
        api_version=AZURE_OPENAI_API_VERSION,
        azure_ad_token_provider=get_bearer_token_provider(
            credential, "https://cognitiveservices.azure.com/.default"
        ),
    )


@lru_cache(maxsize=1)
def get_search_client():
    return SearchClient(AZURE_SEARCH_ENDPOINT, AZURE_SEARCH_INDEX_NAME, credential)


@lru_cache(maxsize=1)
def get_database():
    return CosmosClient(COSMOS_DB_ENDPOINT, credential=credential).get_database_client(COSMOS_DB_DATABASE_NAME)


@app.route('/')
def index():
    """Render the chat interface"""
    return render_template('index.html')


@app.route('/health')
def health():
    """Health check endpoint"""
    return jsonify({'status': 'healthy'}), 200


@app.post('/api/documents')
def export_document():
    from word_export import export
    return export(request, get_search_client, get_openai_client, credential,
                  AZURE_OPENAI_DEPLOYMENT_NAME, AZURE_OPENAI_MODEL_NAME)


@app.route('/api/chat', methods=['POST'])
def chat():
    """
    Handle chat requests with RAG pattern
    """
    try:
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return jsonify({'error': 'A JSON object is required'}), 400
        user_message = data.get('message', '')
        session_id = data.get('session_id')
        user_id = data.get('user_id', 'anonymous')
        
        if not isinstance(user_message, str) or not user_message.strip():
            return jsonify({'error': 'Message is required'}), 400
        if not isinstance(user_id, str) or (session_id is not None and not isinstance(session_id, str)):
            return jsonify({'error': 'Invalid user or session ID'}), 400
        
        # Create new session if needed
        if not session_id:
            session_id = str(uuid.uuid4())
            create_session(session_id, user_id)
        
        # Search for relevant documents
        search_results = search_documents(user_message)
        context = format_search_results(search_results)
        
        # Get conversation history
        history = get_conversation_history(session_id, user_id)
        
        # Build messages for OpenAI
        messages = build_messages(user_message, context, history)
        
        # Get response from Azure OpenAI
        # The Azure deployment alias can stay the same when its underlying model changes.
        token_options = {"max_completion_tokens": 1000}
        if AZURE_OPENAI_MODEL_NAME in {"gpt-4o", "gpt-4o-mini"}:
            token_options = {"temperature": 0.7, "max_tokens": 1000}
        response = get_openai_client().chat.completions.create(
            model=AZURE_OPENAI_DEPLOYMENT_NAME,
            messages=messages,
            **token_options,
        )
        
        assistant_message = response.choices[0].message.content
        
        # Save messages to Cosmos DB
        save_message(session_id, user_id, 'user', user_message)
        save_message(session_id, user_id, 'assistant', assistant_message)
        
        return jsonify({
            'session_id': session_id,
            'message': assistant_message,
            'sources': [{'title': doc.get('title'), 'url': doc.get('url')} 
                       for doc in search_results[:3]]
        })
        
    except Exception as e:
        logger.error(f"Error in chat endpoint: {str(e)}")
        return jsonify({'error': 'Internal server error'}), 500


def search_documents(query: str) -> list:
    """
    Search for relevant documents using Azure Cognitive Search
    """
    try:
        results = get_search_client().search(
            search_text=query,
            top=SEARCH_TOP_K,
            select=['id', 'title', 'content', 'url']
        )
        return [doc for doc in results]
    except Exception as e:
        logger.error(f"Error searching documents: {str(e)}")
        return []


def format_search_results(results: list) -> str:
    """
    Format search results into context string
    """
    if not results:
        return "No relevant documents found."
    
    context_parts = []
    for i, doc in enumerate(results, 1):
        context_parts.append(f"Document {i}:")
        context_parts.append(f"Title: {doc.get('title', 'N/A')}")
        context_parts.append(f"Content: {doc.get('content', 'N/A')[:500]}...")
        context_parts.append("")
    
    return "\n".join(context_parts)


def build_messages(user_message: str, context: str, history: list) -> list:
    """
    Build message array for OpenAI API
    """
    system_message = {
        'role': 'system',
        'content': f"""You are a helpful AI assistant. Use the following context from documents to answer questions.
If the answer is not in the context, say so clearly.

Context:
{context}
"""
    }
    
    messages = [system_message]
    
    # Add conversation history
    for msg in history[-MAX_CONVERSATION_HISTORY:]:
        messages.append({
            'role': msg['role'],
            'content': msg['content']
        })
    
    # Add current user message
    messages.append({
        'role': 'user',
        'content': user_message
    })
    
    return messages


def create_session(session_id: str, user_id: str):
    """
    Create a new chat session in Cosmos DB
    """
    try:
        session = {
            'id': session_id,
            'userId': user_id,
            'createdAt': datetime.now(timezone.utc).replace(tzinfo=None).isoformat(),
            'lastActivity': datetime.now(timezone.utc).replace(tzinfo=None).isoformat()
        }
        get_database().get_container_client(COSMOS_DB_SESSIONS_CONTAINER).create_item(session)
    except Exception as e:
        logger.error(f"Error creating session: {str(e)}")


def save_message(session_id: str, user_id: str, role: str, content: str):
    """
    Save a message to Cosmos DB
    """
    try:
        message = {
            'id': str(uuid.uuid4()),
            'sessionId': session_id,
            'userId': user_id,
            'role': role,
            'content': content,
            'timestamp': datetime.now(timezone.utc).replace(tzinfo=None).isoformat()
        }
        get_database().get_container_client(COSMOS_DB_MESSAGES_CONTAINER).create_item(message)
    except Exception as e:
        logger.error(f"Error saving message: {str(e)}")


def get_conversation_history(session_id: str, user_id: str) -> list:
    """
    Retrieve conversation history from Cosmos DB
    """
    try:
        messages = get_database().get_container_client(COSMOS_DB_MESSAGES_CONTAINER)
        items = list(messages.query_items(
            query="SELECT TOP @limit c.role, c.content FROM c WHERE c.sessionId = @session "
                  "AND c.userId = @user ORDER BY c.timestamp DESC",
            parameters=[{'name': '@limit', 'value': MAX_CONVERSATION_HISTORY},
                        {'name': '@session', 'value': session_id}, {'name': '@user', 'value': user_id}],
            partition_key=session_id,
        ))
        return list(reversed(items))
    except Exception as e:
        logger.error(f"Error retrieving history: {str(e)}")
        return []


if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000, debug=False)

# Made with Bob
