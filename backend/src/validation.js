export const VALID_CATEGORIES = ['Walking', 'Cycling', 'Running', 'Strength', 'Cardio'];

export const MINUTE_MIN = 1;
export const MINUTE_MAX = 1440;
export const CALORIE_MIN = 1;
export const CALORIE_MAX = 100000;

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isValidUUID(value) {
  return typeof value === 'string' && UUID_REGEX.test(value);
}

/**
 * Validates and normalizes a FitnessGoal payload using the exact rules
 * enforced by the FitTrack iOS app.
 */
export function validateGoalPayload(payload, { requireID = false, fallbackID = null } = {}) {
  if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
    return { ok: false, error: 'Request body must be a JSON object.' };
  }

  let id = fallbackID;
  if (payload.id !== undefined) {
    if (!isValidUUID(payload.id)) {
      return { ok: false, error: 'Goal id must be a valid UUID string.' };
    }
    id = payload.id;
  } else if (requireID && !id) {
    return { ok: false, error: 'Goal id is required.' };
  }

  if (typeof payload.title !== 'string') {
    return { ok: false, error: 'Please enter a goal title.' };
  }
  const title = payload.title.trim();
  if (!title) {
    return { ok: false, error: 'Please enter a goal title.' };
  }

  if (!VALID_CATEGORIES.includes(payload.category)) {
    return {
      ok: false,
      error: `Category must be one of: ${VALID_CATEGORIES.join(', ')}.`,
    };
  }

  if (
    !Number.isInteger(payload.targetMinutes) ||
    payload.targetMinutes < MINUTE_MIN ||
    payload.targetMinutes > MINUTE_MAX
  ) {
    return {
      ok: false,
      error: `Minutes must be between ${MINUTE_MIN} and ${MINUTE_MAX}.`,
    };
  }

  if (
    !Number.isInteger(payload.targetCalories) ||
    payload.targetCalories < CALORIE_MIN ||
    payload.targetCalories > CALORIE_MAX
  ) {
    return {
      ok: false,
      error: `Calories must be between ${CALORIE_MIN} and ${CALORIE_MAX}.`,
    };
  }

  if (payload.isCompleted !== undefined && typeof payload.isCompleted !== 'boolean') {
    return { ok: false, error: 'isCompleted must be a boolean.' };
  }

  return {
    ok: true,
    goal: {
      ...(id ? { id } : {}),
      title,
      category: payload.category,
      targetMinutes: payload.targetMinutes,
      targetCalories: payload.targetCalories,
      isCompleted: payload.isCompleted ?? false,
    },
  };
}
