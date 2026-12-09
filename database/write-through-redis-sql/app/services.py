from functools import cache
import os

import certifi
from azure.identity import ManagedIdentityCredential
import pytds
from redis import Redis
from redis.backoff import NoBackoff
from redis.retry import Retry
from redis_entraid.cred_provider import create_from_managed_identity
from redis_entraid.identity_provider import ManagedIdentityType

from workflow import Catalog


@cache
def credential():
    return ManagedIdentityCredential()


def database():
    return pytds.connect(os.environ["SQL_HOST"], database="catalog", cafile=certifi.where(),
                         validate_host=True, timeout=6, login_timeout=4,
                         access_token_callable=lambda: credential().get_token("https://database.windows.net/.default").token)


@cache
def redis_client():
    provider = create_from_managed_identity(ManagedIdentityType.SYSTEM_ASSIGNED, resource="https://redis.azure.com/")
    return Redis(host=os.environ["REDIS_HOST"], port=10000, ssl=True, credential_provider=provider,
                 decode_responses=True, retry=Retry(NoBackoff(), 0), socket_timeout=1, socket_connect_timeout=1)


@cache
def catalog():
    return Catalog(database, redis_client)
