const BUSINESS_TIME_ZONE = "Asia/Jakarta";
const OPENING_TIME_SECONDS = 12 * 60 * 60;
const CLOSING_TIME_SECONDS = 22 * 60 * 60;

const timeToSeconds = (value) => {
  const [hours, minutes, seconds] = value.split(":").map(Number);
  return hours * 3600 + minutes * 60 + seconds;
};

const isBusinessStartTime = (value) => {
  const seconds = timeToSeconds(value);
  return seconds >= OPENING_TIME_SECONDS && seconds < CLOSING_TIME_SECONDS;
};

const isBusinessEndTime = (value) => {
  const seconds = timeToSeconds(value);
  return seconds > OPENING_TIME_SECONDS && seconds <= CLOSING_TIME_SECONDS;
};

const isWithinBusinessHours = (startTime, endTime) =>
  isBusinessStartTime(startTime) && isBusinessEndTime(endTime);

module.exports = {
  BUSINESS_TIME_ZONE,
  isBusinessEndTime,
  isBusinessStartTime,
  isWithinBusinessHours,
  timeToSeconds,
};
