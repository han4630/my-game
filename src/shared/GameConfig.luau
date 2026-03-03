return {
	-- 계단 크기
	STAIR_WIDTH = 8,
	STAIR_HEIGHT = 1.2,
	STAIR_DEPTH = 4,

	-- 계단 간격
	STAIR_Y_STEP = 3,       -- 계단 하나당 높이 차
	STAIR_X_OFFSET = 5,     -- 좌/우 중심에서 떨어진 거리

	-- 게임 풀 크기 (미리 만들어 놓는 계단 수)
	POOL_SIZE = 150,

	-- 이동 트윈
	TWEEN_DURATION = 0.12,

	-- 타이머 (초): 이 시간 안에 키를 누르지 않으면 낙사
	BASE_TIME_LIMIT = 2.0,
	MIN_TIME_LIMIT = 0.45,
	TIME_DECREASE_PER_STAIR = 0.025,

	-- 장애물 확률 (0~1), 첫 10계단은 장애물 없음
	OBSTACLE_CHANCE = 0.25,
	OBSTACLE_START_STAIR = 10,
}
