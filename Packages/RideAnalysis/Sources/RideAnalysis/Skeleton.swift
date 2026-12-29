/// The lines to draw between joints, and the limb each line belongs to.
public enum Skeleton {
    public static let bones: [(from: Joint, to: Joint, limb: Limb)] = [
        (.nose, .neck, .head),
        (.neck, .leftShoulder, .torso), (.neck, .rightShoulder, .torso),
        (.leftShoulder, .leftHip, .torso), (.rightShoulder, .rightHip, .torso), (.leftHip, .rightHip, .torso),
        (.leftShoulder, .leftElbow, .leftArm), (.leftElbow, .leftWrist, .leftArm),
        (.rightShoulder, .rightElbow, .rightArm), (.rightElbow, .rightWrist, .rightArm),
        (.leftHip, .leftKnee, .leftThigh), (.leftKnee, .leftAnkle, .leftShin),
        (.rightHip, .rightKnee, .rightThigh), (.rightKnee, .rightAnkle, .rightShin),
    ]
}
