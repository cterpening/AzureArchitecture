#!/usr/bin/env python3
"""
Simple Azure Batch Job Submission Example

This script demonstrates how to submit a simple batch job to Azure Batch.
It creates a job, adds tasks, and monitors their completion.

Prerequisites:
- pip install azure-batch azure-storage-blob azure-identity
- Set environment variables for authentication
"""

import os
import sys
import time
import datetime
from typing import List

from azure.batch import BatchServiceClient
from azure.batch.batch_auth import SharedKeyCredentials
from azure.batch import models
from azure.storage.blob import BlobServiceClient


class BatchJobManager:
    """Manages Azure Batch job submission and monitoring."""
    
    def __init__(
        self,
        batch_account_name: str,
        batch_account_key: str,
        batch_account_url: str,
        storage_account_name: str,
        storage_account_key: str
    ):
        """Initialize the Batch Job Manager."""
        # Create Batch client
        credentials = SharedKeyCredentials(batch_account_name, batch_account_key)
        self.batch_client = BatchServiceClient(credentials, batch_account_url)
        
        # Create Storage client
        storage_connection_string = (
            f"DefaultEndpointsProtocol=https;"
            f"AccountName={storage_account_name};"
            f"AccountKey={storage_account_key};"
            f"EndpointSuffix=core.windows.net"
        )
        self.blob_client = BlobServiceClient.from_connection_string(storage_connection_string)
    
    def create_job(self, job_id: str, pool_id: str) -> None:
        """Create a new batch job."""
        print(f"Creating job [{job_id}]...")
        
        job = models.JobAddParameter(
            id=job_id,
            pool_info=models.PoolInformation(pool_id=pool_id),
            on_all_tasks_complete=models.OnAllTasksComplete.terminate_job
        )
        
        try:
            self.batch_client.job.add(job)
            print(f"Job [{job_id}] created successfully")
        except models.BatchErrorException as err:
            if err.error.code == "JobExists":
                print(f"Job [{job_id}] already exists")
            else:
                raise
    
    def add_tasks(
        self,
        job_id: str,
        task_count: int,
        command_template: str = None
    ) -> None:
        """Add tasks to the job."""
        print(f"Adding {task_count} tasks to job [{job_id}]...")
        
        if command_template is None:
            command_template = "/bin/bash -c 'echo Task {task_id} running on $(hostname); sleep 10; echo Task {task_id} completed'"
        
        tasks = []
        for i in range(task_count):
            task_id = f"task-{i:04d}"
            command = command_template.format(task_id=task_id, task_number=i)
            
            task = models.TaskAddParameter(
                id=task_id,
                command_line=command,
                user_identity=models.UserIdentity(
                    auto_user=models.AutoUserSpecification(
                        scope=models.AutoUserScope.task,
                        elevation_level=models.ElevationLevel.non_admin
                    )
                )
            )
            tasks.append(task)
        
        # Add tasks in batches
        batch_size = 100
        for i in range(0, len(tasks), batch_size):
            batch = tasks[i:i + batch_size]
            try:
                self.batch_client.task.add_collection(job_id, batch)
                print(f"Added tasks {i} to {min(i + batch_size, len(tasks))}")
            except models.BatchErrorException as err:
                print(f"Error adding tasks: {err}")
                raise
        
        print(f"Successfully added {task_count} tasks")
    
    def add_task_with_resource_files(
        self,
        job_id: str,
        task_id: str,
        command: str,
        input_files: List[str],
        container_name: str = "input"
    ) -> None:
        """Add a task with resource files from blob storage."""
        resource_files = []
        
        for file_path in input_files:
            blob_name = os.path.basename(file_path)
            blob_client = self.blob_client.get_blob_client(
                container=container_name,
                blob=blob_name
            )
            
            # Generate SAS URL
            sas_url = blob_client.url
            
            resource_file = models.ResourceFile(
                http_url=sas_url,
                file_path=blob_name
            )
            resource_files.append(resource_file)
        
        task = models.TaskAddParameter(
            id=task_id,
            command_line=command,
            resource_files=resource_files
        )
        
        self.batch_client.task.add(job_id, task)
        print(f"Added task [{task_id}] with {len(resource_files)} resource files")
    
    def add_task_with_output_files(
        self,
        job_id: str,
        task_id: str,
        command: str,
        output_container: str = "output"
    ) -> None:
        """Add a task that uploads output files to blob storage."""
        # Get container URL
        container_client = self.blob_client.get_container_client(output_container)
        container_url = container_client.url
        
        output_file = models.OutputFile(
            file_pattern="../stdout.txt",
            destination=models.OutputFileDestination(
                container=models.OutputFileBlobContainerDestination(
                    container_url=container_url,
                    path=f"{task_id}/stdout.txt"
                )
            ),
            upload_options=models.OutputFileUploadOptions(
                upload_condition=models.OutputFileUploadCondition.task_completion
            )
        )
        
        task = models.TaskAddParameter(
            id=task_id,
            command_line=command,
            output_files=[output_file]
        )
        
        self.batch_client.task.add(job_id, task)
        print(f"Added task [{task_id}] with output file configuration")
    
    def monitor_tasks(self, job_id: str, timeout_minutes: int = 30) -> bool:
        """Monitor task completion."""
        print(f"Monitoring tasks in job [{job_id}]...")
        
        timeout = datetime.timedelta(minutes=timeout_minutes)
        timeout_expiration = datetime.datetime.now() + timeout
        
        while datetime.datetime.now() < timeout_expiration:
            tasks = list(self.batch_client.task.list(job_id))
            
            incomplete_tasks = [
                task for task in tasks
                if task.state != models.TaskState.completed
            ]
            
            completed_count = len(tasks) - len(incomplete_tasks)
            print(f"Progress: {completed_count}/{len(tasks)} tasks completed")
            
            if not incomplete_tasks:
                print("All tasks completed!")
                return True
            
            # Show task states
            state_counts = {}
            for task in tasks:
                state = task.state.value
                state_counts[state] = state_counts.get(state, 0) + 1
            
            print(f"Task states: {state_counts}")
            
            time.sleep(10)
        
        print("Timeout reached before all tasks completed")
        return False
    
    def get_task_results(self, job_id: str) -> None:
        """Get and display task results."""
        print(f"\nTask Results for job [{job_id}]:")
        print("-" * 80)
        
        tasks = list(self.batch_client.task.list(job_id))
        
        for task in tasks:
            print(f"\nTask: {task.id}")
            print(f"  State: {task.state}")
            print(f"  Exit Code: {task.execution_info.exit_code if task.execution_info else 'N/A'}")
            
            if task.execution_info and task.execution_info.failure_info:
                print(f"  Failure: {task.execution_info.failure_info.message}")
            
            # Get stdout/stderr
            try:
                stdout = self.batch_client.file.get_from_task(
                    job_id, task.id, "stdout.txt"
                )
                print(f"  Output: {stdout.content.decode('utf-8')[:200]}")
            except:
                pass
    
    def cleanup_job(self, job_id: str) -> None:
        """Delete the job."""
        print(f"Deleting job [{job_id}]...")
        try:
            self.batch_client.job.delete(job_id)
            print(f"Job [{job_id}] deleted")
        except models.BatchErrorException as err:
            print(f"Error deleting job: {err}")


def main():
    """Main execution function."""
    # Get configuration from environment variables
    batch_account_name = os.getenv("BATCH_ACCOUNT_NAME")
    batch_account_key = os.getenv("BATCH_ACCOUNT_KEY")
    batch_account_url = os.getenv("BATCH_ACCOUNT_URL")
    storage_account_name = os.getenv("STORAGE_ACCOUNT_NAME")
    storage_account_key = os.getenv("STORAGE_ACCOUNT_KEY")
    
    # Validate configuration
    if not all([
        batch_account_name,
        batch_account_key,
        batch_account_url,
        storage_account_name,
        storage_account_key
    ]):
        print("Error: Missing required environment variables")
        print("Required: BATCH_ACCOUNT_NAME, BATCH_ACCOUNT_KEY, BATCH_ACCOUNT_URL,")
        print("          STORAGE_ACCOUNT_NAME, STORAGE_ACCOUNT_KEY")
        sys.exit(1)
    
    # Parse command line arguments
    import argparse
    parser = argparse.ArgumentParser(description="Submit Azure Batch job")
    parser.add_argument("--job-id", required=True, help="Job ID")
    parser.add_argument("--pool-id", required=True, help="Pool ID")
    parser.add_argument("--task-count", type=int, default=10, help="Number of tasks")
    parser.add_argument("--command", help="Task command template")
    parser.add_argument("--monitor", action="store_true", help="Monitor task completion")
    parser.add_argument("--cleanup", action="store_true", help="Delete job after completion")
    
    args = parser.parse_args()
    
    # Create job manager
    manager = BatchJobManager(
        batch_account_name=batch_account_name,
        batch_account_key=batch_account_key,
        batch_account_url=batch_account_url,
        storage_account_name=storage_account_name,
        storage_account_key=storage_account_key
    )
    
    try:
        # Create job
        manager.create_job(args.job_id, args.pool_id)
        
        # Add tasks
        manager.add_tasks(
            job_id=args.job_id,
            task_count=args.task_count,
            command_template=args.command
        )
        
        # Monitor if requested
        if args.monitor:
            success = manager.monitor_tasks(args.job_id)
            
            if success:
                manager.get_task_results(args.job_id)
        
        # Cleanup if requested
        if args.cleanup:
            manager.cleanup_job(args.job_id)
        
        print("\nJob submission completed successfully!")
        
    except Exception as e:
        print(f"Error: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()

# Made with Bob
