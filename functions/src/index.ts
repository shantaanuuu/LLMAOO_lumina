import {initializeApp} from "firebase-admin/app";
import {getFirestore, Timestamp} from "firebase-admin/firestore";
import {setGlobalOptions} from "firebase-functions";
import {defineSecret} from "firebase-functions/params";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";

initializeApp();
setGlobalOptions({maxInstances: 10});

const geminiApiKey = defineSecret("GEMINI_API_KEY");
const geminiModel = "gemini-2.5-flash";
const geminiEndpoint =
  `https://generativelanguage.googleapis.com/v1beta/models/${geminiModel}:generateContent`;

type FirestoreTask = {
  title: string;
  category: string;
  notes: string;
  status: string;
  priority: string;
  dueDate: Timestamp | null;
  subtasks: Array<{title?: string; isCompleted?: boolean}>;
};

type GeminiCandidate = {
  content?: {
    parts?: Array<{text?: string}>;
  };
};

async function callGemini<T>(
  prompt: string,
  responseJsonSchema: Record<string, unknown>,
): Promise<T> {
  const response = await fetch(geminiEndpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": geminiApiKey.value(),
    },
    body: JSON.stringify({
      contents: [
        {
          parts: [{text: prompt}],
        },
      ],
      generationConfig: {
        responseMimeType: "application/json",
        responseJsonSchema,
        temperature: 0.7,
      },
    }),
  });

  if (!response.ok) {
    const errorText = await response.text();
    logger.error("Gemini API call failed", {status: response.status, errorText});
    throw new HttpsError("internal", "Gemini request failed.");
  }

  const payload = await response.json() as {candidates?: GeminiCandidate[]};
  const text = payload.candidates?.[0]?.content?.parts
    ?.map((part) => part.text ?? "")
    .join("")
    .trim();

  if (!text) {
    throw new HttpsError("internal", "Gemini returned an empty response.");
  }

  try {
    return JSON.parse(text) as T;
  } catch (error) {
    logger.error("Gemini JSON parse failed", {text, error});
    throw new HttpsError("internal", "Gemini returned invalid JSON.");
  }
}

async function getUserTasks(uid: string): Promise<FirestoreTask[]> {
  const snapshot = await getFirestore()
    .collection("users")
    .doc(uid)
    .collection("tasks")
    .orderBy("createdAt", "desc")
    .limit(15)
    .get();

  return snapshot.docs.map((doc) => {
    const data = doc.data() as Partial<FirestoreTask>;
    return {
      title: data.title ?? "",
      category: data.category ?? "Personal",
      notes: data.notes ?? "",
      status: data.status ?? "todo",
      priority: data.priority ?? "medium",
      dueDate: data.dueDate ?? null,
      subtasks: Array.isArray(data.subtasks) ? data.subtasks : [],
    };
  });
}

function buildTaskSummary(tasks: FirestoreTask[]): string {
  if (tasks.length === 0) {
    return "No tasks found for this user.";
  }

  return tasks.map((task, index) => {
    const dueDate = task.dueDate?.toDate().toISOString().split("T")[0] ?? "no due date";
    const subtasks = task.subtasks.length === 0 ?
      "no subtasks" :
      task.subtasks.map((subtask) => {
        const marker = subtask.isCompleted ? "[done]" : "[todo]";
        return `${marker} ${subtask.title ?? "Untitled step"}`;
      }).join(", ");

    return `${index + 1}. ${task.title} | category: ${task.category} | ` +
      `status: ${task.status} | priority: ${task.priority} | due: ${dueDate} | ` +
      `notes: ${task.notes || "none"} | subtasks: ${subtasks}`;
  }).join("\n");
}

const taskDraftSchema = {
  type: "object",
  properties: {
    title: {type: "string"},
    category: {type: "string"},
    notes: {type: "string"},
    priority: {
      type: "string",
      enum: ["low", "medium", "high"],
    },
    suggestedDueDate: {
      type: ["string", "null"],
      description: "Use YYYY-MM-DD if the user clearly implies a date, otherwise null.",
    },
    subtasks: {
      type: "array",
      items: {
        type: "object",
        properties: {
          title: {type: "string"},
        },
        required: ["title"],
      },
    },
  },
  required: ["title", "category", "notes", "priority", "suggestedDueDate", "subtasks"],
};

const studyResponseSchema = {
  type: "object",
  properties: {
    reply: {type: "string"},
    followUps: {
      type: "array",
      items: {type: "string"},
    },
  },
  required: ["reply", "followUps"],
};

export const generateTaskPlan = onCall(
  {secrets: [geminiApiKey]},
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Please sign in to generate tasks.");
    }

    const description = String(request.data?.description ?? "").trim();
    if (!description) {
      throw new HttpsError("invalid-argument", "Task description is required.");
    }

    const prompt = [
      "You are Lumina's task planning assistant for a student productivity app.",
      "Convert the user's natural-language description into one actionable task.",
      "Create realistic subtasks that are short, concrete, and useful.",
      "If the input sounds like a study plan or project, break it into 3 to 7 subtasks.",
      "Set category to one short label like Study, Project, Personal, Health, Exam Prep, Admin.",
      "Set notes to a crisp explanation of the outcome.",
      "Only use high priority for urgent or clearly difficult work.",
      "Only output data that matches the JSON schema.",
      "",
      `User description: ${description}`,
    ].join("\n");

    return callGemini(prompt, taskDraftSchema);
  },
);

export const studyAssistant = onCall(
  {secrets: [geminiApiKey]},
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Please sign in to use Lumina AI.");
    }

    const message = String(request.data?.message ?? "").trim();
    if (!message) {
      throw new HttpsError("invalid-argument", "Message is required.");
    }

    const schedule = Array.isArray(request.data?.schedule) ? request.data.schedule : [];
    const tasks = await getUserTasks(request.auth.uid);
    const taskSummary = buildTaskSummary(tasks);
    const scheduleSummary = schedule.length === 0 ?
      "No schedule provided." :
      JSON.stringify(schedule);

    const prompt = [
      "You are Lumina AI, a warm and smart study assistant inside a student app.",
      "Help with planning, prioritization, understanding workload, study strategy, and motivation.",
      "Use the user's current task list and schedule as context.",
      "If asked to solve or explain a study topic, give a concise, useful explanation.",
      "If asked what to do next, prioritize based on urgency, status, and workload balance.",
      "Do not claim to have done something outside the app.",
      "Keep reply practical and student-friendly.",
      "Also provide 3 short follow-up suggestions for quick-reply chips.",
      "",
      "Current task board:",
      taskSummary,
      "",
      "Today's schedule context:",
      scheduleSummary,
      "",
      `User message: ${message}`,
    ].join("\n");

    return callGemini(prompt, studyResponseSchema);
  },
);
