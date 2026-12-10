// Shared age rules. The product only allows people aged 17 or older to create
// an account, so both registration routes enforce it server-side as well as in
// the app form.

export const MIN_AGE = 17;

/** Age in whole years for a date of birth, or null when it cannot be parsed. */
export function ageFromDob(dob, now = new Date()) {
  const birth = dob instanceof Date ? dob : new Date(dob);
  if (!birth || Number.isNaN(birth.getTime())) return null;

  let age = now.getFullYear() - birth.getFullYear();
  const monthDiff = now.getMonth() - birth.getMonth();
  if (monthDiff < 0 || (monthDiff === 0 && now.getDate() < birth.getDate())) {
    age -= 1;
  }
  return age;
}

/** True when [dob] is a valid date and the person is [minAge] or older. */
export function meetsMinimumAge(dob, minAge = MIN_AGE, now = new Date()) {
  const age = ageFromDob(dob, now);
  return age !== null && age >= minAge;
}
