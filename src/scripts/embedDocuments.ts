import * as fs from 'fs';
import * as path from 'path';
import * as util from 'util';
import { initialiseDb, getEnvVar, parseChromaUrl } from './initialiseDb';
import { ChromaClient } from "chromadb";
import { RecursiveCharacterTextSplitter } from 'langchain/text_splitter';
import * as dotenv from 'dotenv';

dotenv.config();

const readdir = util.promisify(fs.readdir);
const readFile = util.promisify(fs.readFile);
const directoryPath = getEnvVar('DOCUMENTS_FOLDER');
const chromaApiUrl = getEnvVar('CHROMA_DATABASE_URL');
const chromaConfig = parseChromaUrl(chromaApiUrl);

export const chromaClient = new ChromaClient(chromaConfig);

const chunkSize = Number(getEnvVar('CHUNK_SIZE')) || 512;
const chunkOverlap = Number(getEnvVar('CHUNK_OVERLAP')) || 100;

async function getDocumentsFromDirectory(dir: string): Promise<{ documents: string[], ids: string[] }> {
  const files = await readdir(dir);
  const documents: string[] = await Promise.all(files.map(file => readFile(path.join(dir, file), 'utf8')));

  const splitter = new RecursiveCharacterTextSplitter({ chunkSize, chunkOverlap });
  const chunkedDocuments: string[] = [];
  const expandedIds: string[] = [];

  for (const [index, doc] of documents.entries()) {
    const docChunks = await splitter.splitText(doc);
    chunkedDocuments.push(...docChunks);
    expandedIds.push(...docChunks.map((_, chunkIndex) => `${files[index]}-${chunkIndex}`));
  }

  return { documents: chunkedDocuments, ids: expandedIds };
}

async function main() {
  try {
    const collection = await initialiseDb(chromaClient);
    const { documents, ids } = await getDocumentsFromDirectory(directoryPath);
    const BATCH_SIZE = 100; // Process 100 chunks per API call. Adjust if needed.
console.log(`Starting to upsert ${documents.length} document chunks in batches of ${BATCH_SIZE}...`);

for (let i = 0; i < documents.length; i += BATCH_SIZE) {
  // Create a slice for the current batch
  const batchDocuments = documents.slice(i, i + BATCH_SIZE);
  const batchIds = ids.slice(i, i + BATCH_SIZE);

  // Upsert the current batch
  await collection.upsert({ documents: batchDocuments, ids: batchIds });

  console.log(`Upserted batch ${Math.floor(i / BATCH_SIZE) + 1}`);
}


    console.log('Finished upserting all documents');
  } catch (err) {
    console.error('Error during embedding and upserting:', err);
  }
}

main().catch(console.error);